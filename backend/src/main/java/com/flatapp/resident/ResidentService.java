package com.flatapp.resident;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.auth.AccountService;
import com.flatapp.billing.BillingService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.complaint.ComplaintService;
import com.flatapp.file.FileService;
import com.flatapp.occupant.OccupantService;
import com.flatapp.payment.OnlinePaymentService;
import com.flatapp.payment.PaymentService;

/**
 * What a signed-in resident can do (P2-RBL, P2-RCM, P2-RNT) plus the admin decisions on their requests
 * (P2-ADM-02/03). Reads go through the Data API under RLS; every write here first checks that the flat,
 * bill or complaint belongs to the caller via {@code user_flats} (a foreign id is a 404, rule 3).
 */
@Service
public class ResidentService {

	private final JdbcClient db;
	private final BillingService billing;
	private final PaymentService payments;
	private final OnlinePaymentService online;
	private final ComplaintService complaints;
	private final OccupantService occupants;
	private final FileService files;
	private final AccountService accounts;

	ResidentService(JdbcClient db, BillingService billing, PaymentService payments, OnlinePaymentService online,
			ComplaintService complaints, OccupantService occupants, FileService files, AccountService accounts) {
		this.db = db;
		this.billing = billing;
		this.payments = payments;
		this.online = online;
		this.complaints = complaints;
		this.occupants = occupants;
		this.files = files;
		this.accounts = accounts;
	}

	// --- ownership checks -------------------------------------------------------------------

	/** The caller's occupant row for a flat they are linked to. */
	UUID occupantOf(Tenant t, UUID flatId) {
		return db.sql("select occupant_id from user_flats where user_id = ? and flat_id = ? and org_id = ?")
			.params(t.userId(), flatId, t.orgId()).query(UUID.class).optional().orElseThrow(() -> ApiException.notFound("Flat"));
	}

	/** Same rule as the invoices/payments RLS policies: the row's occupant is one of the caller's. */
	private void requireOwn(Tenant t, String table, UUID id) {
		String sql = "select count(*) from " + ("invoices".equals(table) ? "invoices" : "payments")
				+ " where id = ? and org_id = ? and occupant_id in (select occupant_id from user_flats where user_id = ?)";
		if (db.sql(sql).params(id, t.orgId(), t.userId()).query(Integer.class).single() == 0) {
			throw ApiException.notFound("invoices".equals(table) ? "Bill" : "Payment");
		}
	}

	private void requireComplaint(Tenant t, UUID id) {
		var c = complaints.info(t.orgId(), id);
		boolean mine = t.userId().equals(c.raisedBy()) || (c.flatId() != null && db.sql(
				"select count(*) from user_flats where user_id = ? and flat_id = ?").params(t.userId(), c.flatId()).query(Integer.class).single() > 0);
		if (!mine) {
			throw ApiException.notFound("Complaint");
		}
	}

	// --- bills & payments (P2-RBL) -----------------------------------------------------------

	public OnlinePaymentService.CheckoutOrder checkout(Tenant t, UUID invoiceId, BigDecimal amount) {
		requireOwn(t, "invoices", invoiceId);
		return online.createOrder(t.orgId(), invoiceId, amount);
	}

	/** What the receipt screen shows after paying: receipt numbers, amount, method, reference, the balance left. */
	public record Receipt(java.util.List<PaymentService.PaymentInfo> payments, BigDecimal amount, String method, String reference,
			BigDecimal newBalance) {
	}

	public Receipt verify(Tenant t, UUID invoiceId, String orderId, String paymentId, String signature) {
		requireOwn(t, "invoices", invoiceId);
		var paid = online.verifyCheckout(t.orgId(), orderId, paymentId, signature,
				notes -> invoiceId.toString().equals(notes.path("invoice_id").asString()));
		return receipt(t, paid, paymentId);
	}

	/** P2-RBL-01 Home "Pay now": the whole balance of the caller's flat (or a part), spread oldest bill first. */
	public OnlinePaymentService.CheckoutOrder checkoutDues(Tenant t, UUID flatId, BigDecimal amount) {
		return online.createDuesOrder(t.orgId(), flatId, occupantOf(t, flatId), amount);
	}

	public Receipt verifyDues(Tenant t, UUID flatId, String orderId, String paymentId, String signature) {
		UUID occupantId = occupantOf(t, flatId);
		var paid = online.verifyCheckout(t.orgId(), orderId, paymentId, signature,
				notes -> occupantId.toString().equals(notes.path("occupant_id").asString()) && flatId.toString().equals(notes.path("flat_id").asString()));
		return receipt(t, paid, paymentId);
	}

	/** Deposit "Pay now": only the deposit of the caller's own lease (else 404). */
	public OnlinePaymentService.CheckoutOrder checkoutDeposit(Tenant t, UUID leaseId) {
		requireOwnLease(t, leaseId);
		return online.createDepositOrder(t.orgId(), leaseId);
	}

	public Receipt verifyDeposit(Tenant t, UUID leaseId, String orderId, String paymentId, String signature) {
		requireOwnLease(t, leaseId);
		String depositId = occupants.depositOfLease(t.orgId(), leaseId).id().toString();
		var paid = online.verifyCheckout(t.orgId(), orderId, paymentId, signature,
				notes -> depositId.equals(notes.path("deposit_id").asString()) && leaseId.toString().equals(notes.path("lease_id").asString()));
		return receipt(t, paid, paymentId);
	}

	/** The landlord on the resident's "Your owner" card, lease and notices: first active owner admin of the org. */
	public record Owner(String name, String phone, String organization) {
	}

	public Owner owner(Tenant t) {
		return db.sql("""
				select u.name, u.phone, o.name as organization
				  from organizations o
				  left join users u on u.org_id = o.id and u.role = 'OWNER_ADMIN' and u.active and u.deleted_at is null
				 where o.id = ?
				 order by u.created_at
				 limit 1""").params(t.orgId()).query(Owner.class).single();
	}

	private void requireOwnLease(Tenant t, UUID leaseId) {
		if (db.sql("""
				select count(*) from leases where id = ? and org_id = ? and deleted_at is null
				   and occupant_id in (select occupant_id from user_flats where user_id = ?)""")
			.params(leaseId, t.orgId(), t.userId()).query(Integer.class).single() == 0) {
			throw ApiException.notFound("Lease");
		}
	}

	private Receipt receipt(Tenant t, java.util.List<PaymentService.PaymentInfo> paid, String reference) {
		BigDecimal balance = db.sql("""
				select coalesce(sum(total - amount_paid), 0) from invoices where org_id = ? and status in ('UNPAID','PARTIAL','OVERDUE')
				   and occupant_id in (select occupant_id from user_flats where user_id = ?)""")
			.params(t.orgId(), t.userId()).query(BigDecimal.class).single();
		return new Receipt(paid, paid.stream().map(PaymentService.PaymentInfo::amount).reduce(BigDecimal.ZERO, BigDecimal::add),
				"Online (Razorpay)", reference, balance);
	}

	public byte[] invoicePdf(Tenant t, UUID invoiceId) {
		requireOwn(t, "invoices", invoiceId);
		return billing.pdf(t.orgId(), invoiceId);
	}

	public byte[] receiptPdf(Tenant t, UUID paymentId) {
		requireOwn(t, "payments", paymentId);
		return payments.receiptPdf(t.orgId(), paymentId);
	}

	/** RWPayments "Download all receipts": every issued receipt of the caller's tenancy in this flat, as one ZIP. */
	public byte[] receiptsZip(Tenant t, UUID flatId) {
		UUID occupant = occupantOf(t, flatId);
		record Row(UUID id, String receiptNo) {
		}
		List<Row> rows = db.sql("""
				select id, receipt_no from payments
				 where org_id = ? and occupant_id = ? and receipt_no is not null order by paid_at""")
			.params(t.orgId(), occupant).query(Row.class).list();
		if (rows.isEmpty()) {
			throw ApiException.notFound("Receipt");
		}
		var out = new ByteArrayOutputStream();
		try (var zip = new ZipOutputStream(out)) {
			for (Row r : rows) {
				zip.putNextEntry(new ZipEntry(r.receiptNo().replaceAll("[^A-Za-z0-9-]", "_") + ".pdf"));
				zip.write(payments.receiptPdf(t.orgId(), r.id()));
				zip.closeEntry();
			}
		}
		catch (IOException e) {
			throw new UncheckedIOException(e);
		}
		return out.toByteArray();
	}

	// --- complaints (P2-RCM) -----------------------------------------------------------------

	public UUID raiseComplaint(Tenant t, UUID flatId, String category, String title, String description, String preferredVisit,
			List<String> photoKeys) {
		occupantOf(t, flatId);
		return complaints.createForResident(t, flatId, category, title, description, preferredVisit, photoKeys);
	}

	public UUID comment(Tenant t, UUID complaintId, String body, List<String> fileKeys) {
		requireComplaint(t, complaintId);
		return complaints.comment(t, complaintId, body, false, fileKeys);
	}

	public void rate(Tenant t, UUID complaintId, boolean fixed, Integer rating, String feedback) {
		requireComplaint(t, complaintId);
		if (fixed && rating == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose 1 to 5 stars", "rating");
		}
		complaints.residentClose(t, complaintId, fixed, rating, feedback);
	}

	// --- lease (P2-RNT-05, P2-ADM-02) --------------------------------------------------------

	@Transactional
	public UUID requestLeaseChange(Tenant t, UUID flatId, String type, LocalDate date, String note) {
		UUID occupantId = occupantOf(t, flatId);
		var lease = occupants.activeLease(t.orgId(), flatId).filter(l -> l.occupantId().equals(occupantId))
			.orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "NO_ACTIVE_LEASE", "There is no active lease for this flat"));
		if (!date.isAfter(LocalDate.now())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose a date in the future", "requestedDate");
		}
		// checked first: a failed insert would abort the whole transaction; the unique index still guards races
		if (db.sql("select count(*) from lease_requests where lease_id = ? and status = 'PENDING'").param(lease.id()).query(Integer.class).single() > 0) {
			throw pending();
		}
		try {
			return db.sql("""
					insert into lease_requests (org_id, lease_id, flat_id, requested_by, type, requested_date, note)
					values (?, ?, ?, ?, ?, ?, ?) returning id""")
				.params(t.orgId(), lease.id(), flatId, t.userId(), type, date, note == null || note.isBlank() ? null : note.trim())
				.query(UUID.class).single();
		}
		catch (DuplicateKeyException e) {
			throw pending();
		}
	}

	private static ApiException pending() {
		return new ApiException(HttpStatus.CONFLICT, "REQUEST_PENDING", "You already have a request waiting for the owner");
	}

	/** P2-ADM-02: approve or reject with a note. The lease itself is then changed on the flat page (renew / move-out). */
	@Transactional
	public void decideLeaseRequest(Tenant admin, UUID id, boolean approve, String note) {
		var rows = db.sql("""
				update lease_requests set status = ?, decision_note = ?, decided_by = ?, decided_at = now()
				where id = ? and org_id = ? and status = 'PENDING' returning requested_by, type""")
			.params(approve ? "APPROVED" : "REJECTED", note == null || note.isBlank() ? null : note.trim(), admin.userId(), id, admin.orgId())
			.query().listOfRows();
		if (rows.isEmpty()) {
			throw ApiException.notFound("Request");
		}
		String what = "RENEW".equals(rows.get(0).get("type")) ? "Renewal" : "Notice to vacate";
		notifyUser(admin.orgId(), (UUID) rows.get(0).get("requested_by"), "LEASE", what + (approve ? " approved" : " rejected"),
				note, "{}");
	}

	// --- documents (P2-RNT-04, P2-ADM-03) ----------------------------------------------------

	public UUID uploadDocument(Tenant t, UUID flatId, String docType, String fileKey, String fileName, String idLast4) {
		return occupants.addDocument(t, occupantOf(t, flatId), docType, fileKey, fileName, "PENDING", idLast4);
	}

	/** KYC: the tenant updates their own details for the flat they live in. */
	public void updateProfile(Tenant t, UUID flatId, OccupantService.ResidentProfile p) {
		occupants.updateResidentProfile(t.orgId(), occupantOf(t, flatId), p);
	}

	@Transactional
	public void reviewKyc(Tenant admin, UUID occupantId, boolean approve, String reason) {
		UUID user = occupants.reviewKyc(admin, occupantId, approve, reason);
		if (user != null) {
			notifyUser(admin.orgId(), user, "DOCUMENT", approve ? "KYC approved" : "KYC rejected: " + reason.trim(),
					approve ? null : "Open your profile, fix it and save again.", "{}");
		}
	}

	/** Signed download for a file the resident can see: their documents, complaint photos, payment screenshots, the owner's UPI QR. */
	public String fileUrl(Tenant t, String key) {
		int visible = db.sql("""
				select count(*) from (
				  select file_key from occupant_documents where org_id = :org and deleted_at is null
				    and occupant_id in (select occupant_id from user_flats where user_id = :user)
				  union all
				  select a.file_key from complaint_attachments a join complaints c on c.id = a.complaint_id
				   where a.org_id = :org and (c.raised_by = :user or c.flat_id in (select flat_id from user_flats where user_id = :user))
				  union all
				  select unnest(m.file_keys) from complaint_comments m join complaints c on c.id = m.complaint_id
				   where m.org_id = :org and not m.internal
				     and (c.raised_by = :user or c.flat_id in (select flat_id from user_flats where user_id = :user))
				  union all
				  select file_key from payment_proofs where org_id = :org and occupant_id in (select occupant_id from user_flats where user_id = :user)
				  union all
				  select unnest(array[photo_key, id_doc_key, certificate_key]) from police_verifications
				   where org_id = :org and occupant_id in (select occupant_id from user_flats where user_id = :user)
				  union all
				  -- ADR-044: the tenant's own uploads and the registered agreement, never the owner's documents
				  select v #>> '{}' from rent_agreements r, jsonb_path_query(coalesce(r.tenant_part, '{}'), 'strict $.**') v
				   where r.org_id = :org and jsonb_typeof(v) = 'string'
				     and r.occupant_id in (select occupant_id from user_flats where user_id = :user and relation = 'PRIMARY')
				  union all
				  select agreement_key from rent_agreements where org_id = :org
				     and occupant_id in (select occupant_id from user_flats where user_id = :user)
				  union all
				  select upi_qr_key from org_settings where org_id = :org
				) f where f.file_key = :key""")
			.param("org", t.orgId()).param("user", t.userId()).param("key", key).query(Integer.class).single();
		if (visible == 0) {
			throw ApiException.notFound("File");
		}
		return files.downloadUrl(t.orgId(), key);
	}

	// --- notices, notifications, account ------------------------------------------------------

	/** P2-RNT-01. Unknown or foreign notice ids are ignored. */
	public void markNoticeRead(Tenant t, UUID noticeId) {
		db.sql("""
				insert into notice_reads (notice_id, user_id, org_id)
				select id, ?, org_id from notices where id = ? and org_id = ? on conflict do nothing""")
			.params(t.userId(), noticeId, t.orgId()).update();
	}

	/** P2-RNT-03: one notification, or all when {@code id} is null. Works for any signed-in user. */
	public void markNotificationsRead(UUID userId, UUID id) {
		db.sql("update notifications set read_at = now() where user_id = ? and read_at is null and (cast(? as uuid) is null or id = ?)")
			.params(userId, id, id).update();
	}

	/** P2-RNT-07: access ends now; personal details are anonymised after 30 days (migration 0012). */
	@Transactional
	public void deleteAccount(Tenant t) {
		db.sql("delete from user_flats where user_id = ?").param(t.userId()).update();
		accounts.deleteAccount(t.userId());
	}

	void notifyUser(UUID orgId, UUID userId, String type, String title, String body, String dataJson) {
		db.sql("insert into notifications (org_id, user_id, type, title, body, data) values (?, ?, ?, ?, ?, cast(? as jsonb))")
			.params(orgId, userId, type, title, body, dataJson).update();
	}

}
