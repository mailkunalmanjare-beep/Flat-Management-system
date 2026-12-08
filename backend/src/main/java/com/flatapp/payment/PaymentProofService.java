package com.flatapp.payment;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.file.FileService;
import com.flatapp.platform.OrganizationService;

import tools.jackson.databind.json.JsonMapper;

/**
 * ADR-037: no gateway. A resident pays the owner's UPI ID / QR, then sends the screenshot + UTR + amount for one bill
 * or the deposit. The owner approves (a normal UPI payment is recorded, reference = UTR) or rejects with a reason.
 */
@Service
public class PaymentProofService {

	private final JdbcClient db;
	private final PaymentService payments;
	private final OrganizationService organizations;
	private final FileService files;
	private final ScreenshotReader reader;
	private final JsonMapper json;

	/** ponytail: per-instance counter (one Render instance); move to the database if the API ever runs on several. */
	private final Map<UUID, List<Long>> reads = new ConcurrentHashMap<>();

	PaymentProofService(JdbcClient db, PaymentService payments, OrganizationService organizations, FileService files,
			ScreenshotReader reader, JsonMapper json) {
		this.db = db;
		this.payments = payments;
		this.organizations = organizations;
		this.files = files;
		this.reader = reader;
		this.json = json;
	}

	private static void requireProofKey(Tenant t, String fileKey) {
		if (fileKey == null || !fileKey.startsWith("proofs/") || !FileService.belongsTo(t.orgId(), fileKey)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload the payment screenshot", "fileKey");
		}
	}

	private ScreenshotReader.Read readKey(Tenant t, String fileKey) {
		if (!reader.enabled()) {
			return ScreenshotReader.Read.failed();
		}
		String type = fileKey.endsWith(".png") ? "image/png" : "image/jpeg";
		try {
			return reader.read(files.read(t.orgId(), fileKey), type);
		}
		catch (ApiException e) {
			return ScreenshotReader.Read.failed();
		}
	}

	/** ADR-038: fill the resident's form from the screenshot. At most 10 reads per resident per hour (OpenAI cost). */
	public ScreenshotReader.Read readScreenshot(Tenant t, String fileKey) {
		requireProofKey(t, fileKey);
		long now = System.currentTimeMillis();
		var mine = reads.computeIfAbsent(t.userId(), k -> new ArrayList<>());
		synchronized (mine) {
			mine.removeIf(at -> now - at > 3_600_000);
			if (mine.size() >= 10) {
				return ScreenshotReader.Read.failed();
			}
			mine.add(now);
		}
		return readKey(t, fileKey);
	}

	/** ADR-038 warnings for the owner: what the screenshot shows against what the resident sent and the bill. */
	static List<String> flags(ScreenshotReader.Read r, String utr, BigDecimal amount, String ownerUpi, LocalDate today) {
		List<String> f = new ArrayList<>();
		if (!r.ok()) {
			f.add("READ_FAILED");
			return f;
		}
		if (!"SUCCESS".equals(r.status())) {
			f.add("NOT_SUCCESS");
		}
		if (r.utr() != null && !r.utr().equals(utr)) {
			f.add("UTR_CHANGED");
		}
		if (r.amount() != null && r.amount().compareTo(amount) != 0) {
			f.add("AMOUNT_CHANGED");
		}
		if (r.payeeUpi() != null && ownerUpi != null && !r.payeeUpi().equalsIgnoreCase(ownerUpi.trim())) {
			f.add("PAYEE_MISMATCH");
		}
		if (r.paidAt() != null) {
			try {
				LocalDate paid = r.paidAt().length() >= 16 ? LocalDateTime.parse(r.paidAt().substring(0, 16)).toLocalDate()
						: LocalDate.parse(r.paidAt().substring(0, 10));
				if (paid.isBefore(today.minusDays(7))) {
					f.add("DATE_OLD");
				}
			}
			catch (RuntimeException e) {
				// unreadable date: no flag, the owner sees the raw text
			}
		}
		return f;
	}

	/** What the proof pays: one bill or one deposit, its flat/occupant and what is still open on it. */
	record Target(UUID flatId, UUID occupantId, UUID leaseId, BigDecimal balance) {
	}

	/** Amount rules: more than 0, at most the balance; the whole balance when the owner turned partial payments off. */
	static void checkAmount(BigDecimal amount, BigDecimal balance, boolean partialAllowed) {
		if (balance.signum() <= 0) {
			throw new ApiException(HttpStatus.CONFLICT, "NOTHING_DUE", "Nothing is due on this bill");
		}
		if (amount.signum() <= 0 || amount.compareTo(balance) > 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_EXCEEDS_DUE", "Enter an amount up to " + Money.inr(balance), "amount");
		}
		if (!partialAllowed && amount.compareTo(balance) != 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "PARTIAL_NOT_ALLOWED", "Pay the full " + Money.inr(balance), "amount");
		}
	}

	@Transactional
	public UUID submit(Tenant t, UUID invoiceId, UUID leaseId, BigDecimal amount, String utr, String fileKey) {
		if ((invoiceId == null) == (leaseId == null)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose one bill or the deposit");
		}
		requireProofKey(t, fileKey);
		String mine = "occupant_id in (select occupant_id from user_flats where user_id = :user)";
		UUID depositId = null;
		Target target;
		if (invoiceId != null) {
			target = db.sql("select flat_id, occupant_id, null::uuid, total - amount_paid from invoices where id = :id and org_id = :org"
					+ " and status in ('UNPAID','PARTIAL','OVERDUE') and " + mine)
				.param("id", invoiceId).param("org", t.orgId()).param("user", t.userId())
				.query((r, i) -> new Target(r.getObject(1, UUID.class), r.getObject(2, UUID.class), null, r.getBigDecimal(4)))
				.optional().orElseThrow(() -> ApiException.notFound("Bill"));
		}
		else {
			var row = db.sql("select d.id, l.flat_id, l.occupant_id, d.amount - d.received from deposits d join leases l on l.id = d.lease_id"
					+ " where l.id = :id and l.org_id = :org and d.status <> 'SETTLED' and l." + mine)
				.param("id", leaseId).param("org", t.orgId()).param("user", t.userId())
				.query((r, i) -> Map.entry(r.getObject(1, UUID.class),
						new Target(r.getObject(2, UUID.class), r.getObject(3, UUID.class), leaseId, r.getBigDecimal(4))))
				.optional().orElseThrow(() -> ApiException.notFound("Deposit"));
			depositId = row.getKey();
			target = row.getValue();
		}
		BigDecimal amt = Money.round(amount);
		var settings = organizations.settings(t.orgId());
		checkAmount(amt, target.balance(), settings.allowPartialPayments());
		// read again here: the owner's warnings never depend on what the app says it read
		var read = readKey(t, fileKey);
		var aiFlags = flags(read, utr, amt, settings.upiId(), Money.today());
		try {
			return db.sql("""
					insert into payment_proofs (org_id, flat_id, occupant_id, invoice_id, deposit_id, amount, utr, file_key, submitted_by, ai_read, ai_flags)
					values (?, ?, ?, ?, ?, ?, ?, ?, ?, cast(? as jsonb), cast(? as text[])) returning id""")
				.params(t.orgId(), target.flatId(), target.occupantId(), invoiceId, depositId, amt, utr, fileKey, t.userId(),
						json.writeValueAsString(read), "{" + String.join(",", aiFlags) + "}")
				.query(UUID.class).single();
		}
		catch (DataIntegrityViolationException e) {
			String m = String.valueOf(e.getMessage());
			if (m.contains("payment_proofs_utr_uq")) {
				throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_UTR", "This UTR was already sent", "utr");
			}
			throw new ApiException(HttpStatus.CONFLICT, "PROOF_PENDING", "A payment for this bill is already waiting for the owner");
		}
	}

	record Proof(UUID id, UUID invoiceId, UUID depositId, UUID leaseId, BigDecimal amount, String utr, LocalDate paidOn, UUID submittedBy) {
	}

	private Proof pending(Tenant admin, UUID id) {
		return db.sql("""
				select p.id, p.invoice_id, p.deposit_id, d.lease_id, p.amount, p.utr, (p.created_at at time zone 'Asia/Kolkata')::date, p.submitted_by
				from payment_proofs p left join deposits d on d.id = p.deposit_id
				where p.id = ? and p.org_id = ? and p.status = 'PENDING' for update of p""")
			.params(id, admin.orgId())
			.query((r, i) -> new Proof(r.getObject(1, UUID.class), r.getObject(2, UUID.class), r.getObject(3, UUID.class),
					r.getObject(4, UUID.class), r.getBigDecimal(5), r.getString(6), r.getObject(7, LocalDate.class), r.getObject(8, UUID.class)))
			.optional().orElseThrow(() -> ApiException.notFound("Payment proof"));
	}

	/** Records the UPI payment exactly like the owner's "Record payment" (receipt, bill/deposit updated, resident notified). */
	@Transactional
	public PaymentService.PaymentInfo approve(Tenant admin, UUID id) {
		Proof p = pending(admin, id);
		var req = new PaymentController.PaymentRequest(p.invoiceId(), p.amount(), "UPI", p.utr(), p.paidOn(), "UPI screenshot approved");
		var paid = p.invoiceId() != null ? payments.recordInvoicePayment(admin, req, "proof:" + id)
				: payments.recordDeposit(admin, p.leaseId(), req, "proof:" + id);
		db.sql("update payment_proofs set status = 'APPROVED', payment_id = ?, reviewed_by = ?, reviewed_at = now() where id = ?")
			.params(paid.id(), admin.userId(), id).update();
		return paid;
	}

	@Transactional
	public void reject(Tenant admin, UUID id, String reason) {
		if (reason == null || reason.isBlank()) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED", "Write why the payment is not accepted", "reason");
		}
		Proof p = pending(admin, id);
		db.sql("update payment_proofs set status = 'REJECTED', reject_reason = ?, reviewed_by = ?, reviewed_at = now() where id = ?")
			.params(reason.trim(), admin.userId(), id).update();
		db.sql("insert into notifications (org_id, user_id, type, title, body, data) values (?, ?, 'PAYMENT', ?, ?, '{}'::jsonb)")
			.params(admin.orgId(), p.submittedBy(), "Payment not accepted: " + reason.trim(), "Check the amount and UTR and upload again.")
			.update();
	}

	/** The owner's UPI QR image (Settings → Billing); null removes it. */
	public void setUpiQr(Tenant owner, String key) {
		if (key != null && (!key.startsWith("qr/") || !FileService.belongsTo(owner.orgId(), key))) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload the QR image again", "key");
		}
		db.sql("update org_settings set upi_qr_key = ?, updated_at = now() where org_id = ?").params(key, owner.orgId()).update();
	}

}
