package com.flatapp.billing;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import jakarta.persistence.LockModeType;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Pdf;
import com.flatapp.common.Tenant;
import com.flatapp.occupant.OccupantService;
import com.flatapp.occupant.OccupantService.LeaseInfo;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;

/**
 * Charges and invoices (P1-BILL-01, 03..11). Money rules live in {@link InvoiceCalculator};
 * this class adds numbering, idempotency, locking and transactions.
 */
@Service
public class BillingService {

	private static final Logger log = LoggerFactory.getLogger(BillingService.class);

	public record InvoiceInfo(UUID id, UUID flatId, UUID occupantId, UUID leaseId, String invoiceNo, String kind, String period,
			LocalDate issueDate, LocalDate dueDate, BigDecimal total, BigDecimal amountPaid, String status) {

		public BigDecimal balance() {
			return total.subtract(amountPaid);
		}
	}

	public record GenerateResult(int created, int alreadyBilled, List<String> errors) {
	}

	private final InvoiceRepository invoices;
	private final ItemRepository items;
	private final ChargeRepository charges;
	private final OccupantService occupants;
	private final PropertyService properties;
	private final OrganizationService organizations;
	private final TransactionTemplate newTx;

	BillingService(InvoiceRepository invoices, ItemRepository items, ChargeRepository charges, OccupantService occupants,
			PropertyService properties, OrganizationService organizations, PlatformTransactionManager txm) {
		this.invoices = invoices;
		this.items = items;
		this.charges = charges;
		this.occupants = occupants;
		this.properties = properties;
		this.organizations = organizations;
		this.newTx = new TransactionTemplate(txm);
		this.newTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
	}

	// --- charges (P1-BILL-01) ------------------------------------------------------------------

	@Transactional
	public SavedCharge saveCharge(Tenant t, UUID id, BillingController.ChargeRequest req) {
		properties.flatInfo(t.orgId(), req.flatId());
		Charge c = id == null ? new Charge(t.orgId(), req.flatId())
				: charges.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Charge"));
		if (!c.flatId.equals(req.flatId())) {
			throw ApiException.notFound("Charge");
		}
		if (req.activeTo() != null && req.activeTo().isBefore(req.activeFrom())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "End date must be after the start date", "activeTo");
		}
		c.chargeType = req.chargeType();
		c.calc = req.calc();
		c.rate = Money.round(req.rate());
		c.label = req.label() == null || req.label().isBlank() ? null : req.label().trim();
		c.activeFrom = req.activeFrom();
		c.activeTo = req.activeTo();
		c = charges.save(c);
		return new SavedCharge(c.id, id == null ? billMonthsAlreadyBilled(t, c) : List.of());
	}

	/** The charge and the months it was billed at once (ADR-040), e.g. ["2026-12"]. */
	public record SavedCharge(UUID id, List<String> billedNow) {
	}

	/**
	 * ADR-040: a new monthly charge whose months already have their rent bill (issued bills are never edited) gets its own
	 * bill for each of those months now, full amount, so the tenant sees it with Pay now at once. Later months carry it
	 * as a line of the rent bill.
	 */
	private List<String> billMonthsAlreadyBilled(Tenant t, Charge c) {
		var lease = occupants.activeLease(t.orgId(), c.flatId).orElse(null);
		if (lease == null) {
			return List.of();
		}
		var flat = properties.flatInfo(t.orgId(), c.flatId);
		LocalDate today = Money.today();
		List<String> billed = new ArrayList<>();
		for (Invoice rent : invoices.monthlyFrom(t.orgId(), c.flatId, YearMonth.from(c.activeFrom).toString())) {
			YearMonth p = YearMonth.parse(rent.period);
			boolean active = c.activeTo == null || !c.activeTo.isBefore(p.atDay(1));
			if ("CANCELLED".equals(rent.status) || !active || !lease.id().equals(rent.leaseId)) {
				continue;
			}
			var line = InvoiceCalculator.chargeLine(c.rule(), flat.areaSqft(), InvoiceCalculator.month(p));
			if (line == null || line.amount().signum() <= 0) {
				continue;
			}
			LocalDate due = rent.dueDate.isBefore(today) ? today : rent.dueDate;
			save(t.orgId(), c.flatId, lease, "ADHOC", p.toString(), today, due, List.of(line), t.userId());
			billed.add(p.toString());
		}
		return billed;
	}

	@Transactional
	public void removeCharge(Tenant t, UUID id) {
		charges.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Charge")).deletedAt = Instant.now();
	}

	// --- monthly generation (P1-BILL-03, 04, 06, 11) ------------------------------------------------

	/** Daily job (Cron → jobs queue): every org whose plan has automatic invoices. */
	public GenerateResult generateDue() {
		LocalDate today = Money.today();
		int created = 0, existing = 0;
		List<String> errors = new ArrayList<>();
		for (UUID orgId : organizations.activeOrgsWithFeature("AUTO_INVOICE")) {
			var s = organizations.settings(orgId);
			// each lease has its own payment day: try this and next month, generate() skips leases whose day has not come
			for (YearMonth p : List.of(YearMonth.from(today), YearMonth.from(today).plusMonths(1))) {
				GenerateResult r = generate(orgId, null, p, null, s.leadDays());
				created += r.created();
				existing += r.alreadyBilled();
				errors.addAll(r.errors());
			}
		}
		return new GenerateResult(created, existing, errors);
	}

	/** "Generate now" for one property (or all) and one month; available on every plan. */
	public GenerateResult generateNow(Tenant t, UUID propertyId, YearMonth period) {
		if (propertyId != null) {
			properties.requireProperty(t.orgId(), propertyId);
		}
		return generate(t.orgId(), propertyId, period, t.userId(), null);
	}

	/**
	 * One transaction per flat: a failing flat is reported and skipped, the others are billed.
	 * Running twice creates nothing new (exists check + unique index invoices_monthly_uq).
	 */
	GenerateResult generate(UUID orgId, UUID propertyId, YearMonth period, UUID createdBy, Integer autoLeadDays) {
		LocalDate today = Money.today();
		int created = 0, existing = 0;
		List<String> errors = new ArrayList<>();
		for (LeaseInfo lease : occupants.activeLeases(orgId, period.atDay(1), period.atEndOfMonth())) {
			if (autoLeadDays != null && today.isBefore(InvoiceCalculator.generationDate(period, lease.dueDay(), lease.startDate(), autoLeadDays))) {
				continue; // daily job: N days before this lease's payment day
			}
			try {
				Boolean made = newTx.execute(tx -> billLease(orgId, propertyId, lease, period, today, createdBy));
				if (Boolean.TRUE.equals(made)) {
					created++;
				}
				else if (Boolean.FALSE.equals(made)) {
					existing++;
				}
			}
			catch (DataIntegrityViolationException e) {
				existing++; // a parallel run billed this flat first; our number was rolled back (no gap)
			}
			catch (RuntimeException e) {
				log.error("Invoice generation failed org={} lease={} period={}", orgId, lease.id(), period, e);
				errors.add("Flat " + lease.flatId() + ": " + e.getMessage());
			}
		}
		return new GenerateResult(created, existing, errors);
	}

	/**
	 * One lease, one month: true = billed now, false = already billed, null = nothing to bill. The nightly job, "Generate
	 * now" and the first bill of a new lease all come here, so a month is never billed twice (exists check + unique index).
	 */
	private Boolean billLease(UUID orgId, UUID propertyId, LeaseInfo lease, YearMonth period, LocalDate today, UUID createdBy) {
		var flat = properties.flatInfo(orgId, lease.flatId());
		if (propertyId != null && !propertyId.equals(flat.propertyId())) {
			return null;
		}
		if (invoices.existsMonthly(lease.flatId(), period.toString())) {
			return false;
		}
		var rules = charges.live(orgId, lease.flatId()).stream().map(Charge::rule).toList();
		var lines = InvoiceCalculator.monthlyLines(period, lease.dueDay(), lease.startDate(), lease.endDate(), lease.monthlyRent(),
				flat.areaSqft(), rules);
		if (lines.isEmpty()) {
			return null;
		}
		LocalDate due = InvoiceCalculator.dueFor(period, lease.dueDay(), lease.startDate());
		save(orgId, lease.flatId(), lease, "MONTHLY", period.toString(), today, due.isBefore(today) ? today : due, lines, createdBy);
		return true;
	}

	/**
	 * P1-BILL-03 first bill: right after a new lease commits, bill the months whose generation date has already passed
	 * (same rule as the nightly job), so the tenant sees the bill now. A lease starting in the future gets no bill yet.
	 * A failure is logged; the nightly job retries it.
	 */
	@TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
	public void onLeaseCreated(OccupantService.LeaseCreated e) {
		billNewLease(e.orgId(), e.leaseId(), e.createdBy());
	}

	int billNewLease(UUID orgId, UUID leaseId, UUID createdBy) {
		LocalDate today = Money.today();
		var lease = occupants.lease(orgId, leaseId);
		int made = 0;
		for (YearMonth p : InvoiceCalculator.firstBillPeriods(today, lease.startDate(), lease.dueDay(), organizations.settings(orgId).leadDays())) {
			try {
				if (Boolean.TRUE.equals(newTx.execute(tx -> billLease(orgId, null, lease, p, today, createdBy)))) {
					made++;
				}
			}
			catch (DataIntegrityViolationException ex) {
				// the nightly job billed it at the same moment
			}
			catch (RuntimeException ex) {
				log.error("First bill failed org={} lease={} period={}", orgId, leaseId, p, ex);
			}
		}
		return made;
	}

	// --- ad hoc, cancel (P1-BILL-05, 10) ------------------------------------------------------------

	@Transactional
	public UUID createAdhoc(Tenant t, BillingController.AdhocRequest req) {
		properties.flatInfo(t.orgId(), req.flatId());
		LocalDate today = Money.today();
		if (req.dueDate().isBefore(today)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Due date cannot be in the past", "dueDate");
		}
		var lease = occupants.activeLease(t.orgId(), req.flatId()).orElse(null);
		var lines = req.items().stream()
			.map(i -> InvoiceCalculator.manual(i.chargeType(), i.description(), i.qty(), i.rate()))
			.toList();
		return save(t.orgId(), req.flatId(), lease, "ADHOC", req.period(), today, req.dueDate(), lines, t.userId()).id;
	}

	/** P1-BILL-10: reason mandatory (kept in the audit log); a paid amount must be reversed first. */
	@Transactional
	public void cancel(Tenant t, UUID id, String reason) {
		Invoice inv = invoices.lock(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Invoice"));
		cancel(inv, reason);
	}

	private void cancel(Invoice inv, String reason) {
		if ("CANCELLED".equals(inv.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_CANCELLED", "This invoice is already cancelled");
		}
		if (inv.amountPaid.signum() > 0) {
			throw new ApiException(HttpStatus.CONFLICT, "INVOICE_HAS_PAYMENTS",
					"This invoice has payments. Reverse them first, then cancel.");
		}
		inv.status = "CANCELLED";
		inv.cancelReason = reason.trim();
		inv.cancelledAt = Instant.now();
	}

	// --- move-out (P1-OCC-06) ----------------------------------------------------------------------

	/**
	 * ADR-040 move-out: bills already issued stay as they are (no pro-rated final bill). Unpaid monthly bills for months
	 * after the move-out month are cancelled; the nightly job makes no new ones (the lease has ended).
	 */
	@Transactional
	public void closeAfterMoveOut(UUID orgId, LeaseInfo lease) {
		LocalDate end = lease.endedOn();
		String after = YearMonth.from(end).plusMonths(1).toString();
		for (Invoice inv : invoices.monthlyFrom(orgId, lease.flatId(), after)) {
			if (inv.amountPaid.signum() == 0 && !"CANCELLED".equals(inv.status)) {
				cancel(inv, "Moved out on " + Money.date(end));
			}
		}
	}

	// --- public API for payments ---------------------------------------------------------------------

	@Transactional(readOnly = true)
	public InvoiceInfo invoice(UUID orgId, UUID id) {
		return invoices.findByIdAndOrgId(id, orgId).orElseThrow(() -> ApiException.notFound("Invoice")).info();
	}

	/** Unpaid invoices of a flat, oldest first (settlement, resident home). */
	@Transactional(readOnly = true)
	public List<InvoiceInfo> openInvoices(UUID orgId, UUID flatId) {
		return invoices.open(orgId, flatId).stream().map(Invoice::info).toList();
	}

	/** Unpaid invoices due on a date (reminders, P1-NOT-03): never PAID or CANCELLED (AC). */
	@Transactional(readOnly = true)
	public List<InvoiceInfo> unpaidDueOn(UUID orgId, LocalDate due) {
		return invoices.unpaidDueOn(orgId, due).stream().map(Invoice::info).toList();
	}

	/**
	 * Adds a payment to an invoice: row lock, amount ≤ balance (P1-PAY AC), new status. Joins the caller's transaction.
	 */
	@Transactional
	public InvoiceInfo applyPayment(UUID orgId, UUID invoiceId, BigDecimal amount) {
		Invoice inv = invoices.lock(invoiceId, orgId).orElseThrow(() -> ApiException.notFound("Invoice"));
		if ("CANCELLED".equals(inv.status) || "PAID".equals(inv.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "INVOICE_NOT_PAYABLE",
					"CANCELLED".equals(inv.status) ? "This invoice is cancelled" : "This invoice is already paid");
		}
		if (amount.compareTo(inv.balance()) > 0) {
			String b = Money.inr(inv.balance());
			throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_EXCEEDS_DUE",
					"Payment is more than the balance (" + b + "). Enter " + b + " or less.", "amount");
		}
		inv.amountPaid = inv.amountPaid.add(amount);
		inv.refreshStatus(Money.today());
		return inv.info();
	}

	/** Takes a reversed payment off the invoice (P1-PAY-08). */
	@Transactional
	public InvoiceInfo unapplyPayment(UUID orgId, UUID invoiceId, BigDecimal amount) {
		Invoice inv = invoices.lock(invoiceId, orgId).orElseThrow(() -> ApiException.notFound("Invoice"));
		inv.amountPaid = inv.amountPaid.subtract(amount).max(BigDecimal.ZERO);
		if (!"CANCELLED".equals(inv.status)) {
			inv.refreshStatus(Money.today());
		}
		return inv.info();
	}

	// --- PDF (P1-BILL-09) ------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public byte[] pdf(UUID orgId, UUID id) {
		Invoice inv = invoices.findByIdAndOrgId(id, orgId).orElseThrow(() -> ApiException.notFound("Invoice"));
		var s = organizations.settings(orgId);
		var brand = organizations.brand(orgId);
		byte[] logo = organizations.logo(brand, orgId);
		var flat = properties.flatInfo(orgId, inv.flatId);
		String occupant = inv.occupantId == null ? "—" : occupants.occupantInfo(orgId, inv.occupantId).name();
		List<List<String>> rows = new ArrayList<>();
		for (InvoiceItem i : items.findByInvoiceIdOrderByChargeType(inv.id)) {
			rows.add(List.of(i.description, i.qty.stripTrailingZeros().toPlainString(), Pdf.rs(i.rate), Pdf.rs(i.amount)));
		}
		rows.add(List.of("=Total", "", "", Pdf.rs(inv.total)));
		rows.add(List.of("Paid", "", "", Pdf.rs(inv.amountPaid)));
		rows.add(List.of("=Balance due", "", "", Pdf.rs(inv.balance())));
		String link = invoices.openPaymentLink(inv.id);
		return Pdf.build(p -> {
			p.title(brand.name(), logo).small("Invoice " + inv.invoiceNo + ("CANCELLED".equals(inv.status) ? "  ·  CANCELLED" : ""));
			p.facts(List.of(
					new String[] { "Flat", flat.label() },
					new String[] { "Billed to", occupant },
					new String[] { "Issue date", Money.date(inv.issueDate) },
					new String[] { "Due date", Money.date(inv.dueDate) },
					new String[] { "Status", inv.status }));
			p.table(List.of("Item", "Qty", "Rate", "Amount"), rows, new float[] { 6, 1, 2, 2 }, 2, 3);
			p.heading("How to pay");
			if (link != null) {
				p.text("Pay online: " + link);
			}
			if (s.upiId() != null) {
				p.text("UPI: " + s.upiId());
			}
			if (s.bankDetails() != null) {
				p.text("Bank: " + String.join(" · ", s.bankDetails().values()));
			}
			if ("CANCELLED".equals(inv.status)) {
				p.small("Cancelled: " + inv.cancelReason);
			}
		});
	}

	// --- helpers -------------------------------------------------------------------------------

	private Invoice save(UUID orgId, UUID flatId, LeaseInfo lease, String kind, String period, LocalDate issue, LocalDate due,
			List<InvoiceCalculator.Line> lines, UUID createdBy) {
		Invoice inv = new Invoice(orgId, flatId, kind, organizations.nextNumber(orgId, "INVOICE", issue), createdBy);
		inv.leaseId = lease == null ? null : lease.id();
		inv.occupantId = lease == null ? null : lease.occupantId();
		inv.period = period;
		inv.issueDate = issue;
		inv.dueDate = due;
		inv.graceDays = lease == null ? Math.min(organizations.settings(orgId).graceDays(), 30) : lease.graceDays();
		inv.subtotal = InvoiceCalculator.total(lines);
		inv.total = inv.subtotal;
		invoices.saveAndFlush(inv);
		for (var l : lines) {
			items.save(new InvoiceItem(orgId, inv.id, l));
		}
		return inv;
	}

}

interface InvoiceRepository extends JpaRepository<Invoice, UUID> {

	Optional<Invoice> findByIdAndOrgId(UUID id, UUID orgId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select i from Invoice i where i.id = :id and i.orgId = :orgId")
	Optional<Invoice> lock(UUID id, UUID orgId);

	@Query("select count(i) > 0 from Invoice i where i.flatId = :flatId and i.period = :period and i.kind = 'MONTHLY'")
	boolean existsMonthly(UUID flatId, String period);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select i from Invoice i where i.orgId = :orgId and i.flatId = :flatId and i.kind = 'MONTHLY' and i.period >= :period")
	List<Invoice> monthlyFrom(UUID orgId, UUID flatId, String period);

	@Query("""
			select i from Invoice i where i.orgId = :orgId and i.flatId = :flatId
			  and i.status in ('UNPAID','PARTIAL','OVERDUE') order by i.dueDate, i.invoiceNo""")
	List<Invoice> open(UUID orgId, UUID flatId);

	@Query("select i from Invoice i where i.orgId = :orgId and i.dueDate = :due and i.status in ('UNPAID','PARTIAL','OVERDUE')")
	List<Invoice> unpaidDueOn(UUID orgId, LocalDate due);

	@Query(value = """
			select short_url from payment_links where invoice_id = :invoiceId and status = 'CREATED'
			order by created_at desc limit 1""", nativeQuery = true)
	String openPaymentLink(UUID invoiceId);

}

interface ItemRepository extends JpaRepository<InvoiceItem, UUID> {

	List<InvoiceItem> findByInvoiceIdOrderByChargeType(UUID invoiceId);

}

interface ChargeRepository extends JpaRepository<Charge, UUID> {

	@Query("select c from Charge c where c.id = :id and c.orgId = :orgId and c.deletedAt is null")
	Optional<Charge> findLive(UUID id, UUID orgId);

	@Query("select c from Charge c where c.orgId = :orgId and c.flatId = :flatId and c.deletedAt is null order by c.chargeType")
	List<Charge> live(UUID orgId, UUID flatId);

}
