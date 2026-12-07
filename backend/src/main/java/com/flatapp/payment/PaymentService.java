package com.flatapp.payment;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import com.flatapp.billing.BillingService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Pdf;
import com.flatapp.common.Tenant;
import com.flatapp.occupant.OccupantService;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;

/**
 * Offline and online payments, receipts, deposits, reversals (P1-PAY-01..03, 05..08).
 * Every money change: one transaction, invoice/deposit row locked, amount checked, idempotent.
 */
@Service
public class PaymentService {

	private static final Logger log = LoggerFactory.getLogger(PaymentService.class);

	public record PaymentInfo(UUID id, String type, BigDecimal amount, String mode, String receiptNo, UUID invoiceId, UUID flatId) {
	}

	/** Published after commit so notifications never block or roll back a payment. */
	public record PaymentRecorded(UUID orgId, UUID paymentId, UUID invoiceId, UUID flatId, BigDecimal amount, String receiptNo) {
	}

	private final PaymentRepository payments;
	private final BillingService billing;
	private final OccupantService occupants;
	private final PropertyService properties;
	private final OrganizationService organizations;
	private final ApplicationEventPublisher events;
	private final TransactionTemplate tx;

	PaymentService(PaymentRepository payments, BillingService billing, OccupantService occupants, PropertyService properties,
			OrganizationService organizations, ApplicationEventPublisher events, PlatformTransactionManager txm) {
		this.payments = payments;
		this.billing = billing;
		this.occupants = occupants;
		this.properties = properties;
		this.organizations = organizations;
		this.events = events;
		this.tx = new TransactionTemplate(txm);
	}

	/**
	 * P1-PAY-01/02/03: offline payment against an invoice. Partial allowed; more than the balance is refused.
	 * The same Idempotency-Key returns the first payment instead of recording a second one.
	 */
	public PaymentInfo recordInvoicePayment(Tenant t, PaymentController.PaymentRequest req, String idempotencyKey) {
		return idempotent(t.orgId(), idempotencyKey, () -> {
			var inv = billing.applyPayment(t.orgId(), req.invoiceId(), Money.round(req.amount()));
			Payment p = new Payment(t.orgId(), "INVOICE", Money.round(req.amount()), req.mode(), t.userId());
			p.invoiceId = inv.id();
			p.flatId = inv.flatId();
			p.occupantId = inv.occupantId();
			fill(p, req, idempotencyKey);
			p.receiptNo = organizations.nextNumber(t.orgId(), "RECEIPT", LocalDate.ofInstant(p.paidAt, Money.IST));
			payments.saveAndFlush(p);
			events.publishEvent(new PaymentRecorded(t.orgId(), p.id, inv.id(), inv.flatId(), p.amount, p.receiptNo));
			return p;
		});
	}

	/** P1-PAY-07: deposit received for a lease. */
	public PaymentInfo recordDeposit(Tenant t, UUID leaseId, PaymentController.PaymentRequest req, String idempotencyKey) {
		return idempotent(t.orgId(), idempotencyKey, () -> {
			var lease = occupants.lease(t.orgId(), leaseId);
			var dep = occupants.depositOfLease(t.orgId(), leaseId);
			occupants.depositReceived(t.orgId(), dep.id(), Money.round(req.amount()));
			Payment p = new Payment(t.orgId(), "DEPOSIT", Money.round(req.amount()), req.mode(), t.userId());
			p.depositId = dep.id();
			p.flatId = lease.flatId();
			p.occupantId = lease.occupantId();
			fill(p, req, idempotencyKey);
			p.receiptNo = organizations.nextNumber(t.orgId(), "RECEIPT", LocalDate.ofInstant(p.paidAt, Money.IST));
			payments.saveAndFlush(p);
			return p;
		});
	}

	/** P1-PAY-08: a wrongly recorded offline payment gets a REVERSAL row; nothing is deleted. */
	@Transactional
	public PaymentInfo reverse(Tenant t, UUID paymentId, String reason) {
		Payment orig = payments.findByIdAndOrgId(paymentId, t.orgId()).orElseThrow(() -> ApiException.notFound("Payment"));
		if (!"MANUAL".equals(orig.source) || !List.of("INVOICE", "DEPOSIT").contains(orig.type) || "DEPOSIT".equals(orig.mode)) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_REVERSIBLE", "Only offline rent or deposit payments can be reversed");
		}
		if (payments.existsByReversesPaymentId(paymentId)) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_REVERSED", "This payment is already reversed");
		}
		if (orig.invoiceId != null) {
			billing.unapplyPayment(t.orgId(), orig.invoiceId, orig.amount);
		}
		else {
			occupants.depositReceivedReversed(t.orgId(), orig.depositId, orig.amount);
		}
		Payment r = new Payment(t.orgId(), "REVERSAL", orig.amount, orig.mode, t.userId());
		r.invoiceId = orig.invoiceId;
		r.depositId = orig.depositId;
		r.flatId = orig.flatId;
		r.occupantId = orig.occupantId;
		r.reversesPaymentId = orig.id;
		r.note = reason.trim();
		r.reference = orig.receiptNo;
		try {
			return payments.saveAndFlush(r).info();
		}
		catch (DataIntegrityViolationException e) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_REVERSED", "This payment is already reversed");
		}
	}

	// --- move-out settlement (P1-OCC-06) ---------------------------------------------------------

	public record Settlement(UUID leaseId, BigDecimal depositHeld, List<OccupantService.Deduction> deductions,
			BigDecimal duesPaidFromDeposit, BigDecimal refund, BigDecimal duesLeft, String finalInvoiceNo) {
	}

	/**
	 * End date → final pro-rated invoice → deposit pays the dues (oldest first) → deductions kept →
	 * the rest refunded. deposit held = dues paid + deductions + refund, so the settlement balances to ₹0.00.
	 */
	@Transactional
	public Settlement moveOut(Tenant t, UUID leaseId, LocalDate endDate, String refundMode) {
		var lease = occupants.endLease(t.orgId(), leaseId, endDate);
		var fin = billing.finalInvoice(t.orgId(), lease, t.userId());
		var dep = occupants.depositOfLease(t.orgId(), leaseId);
		BigDecimal held = dep.received().subtract(dep.refunded());
		BigDecimal deductions = dep.totalDeductions();
		if (deductions.compareTo(held) > 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "DEDUCTIONS_EXCEED_DEPOSIT",
					"Deductions (" + Money.inr(deductions) + ") are more than the deposit held (" + Money.inr(held) + ")");
		}
		BigDecimal available = held.subtract(deductions);
		BigDecimal paidFromDeposit = BigDecimal.ZERO;
		// only this tenant's bills: an earlier tenant's dues of the same flat are never paid from this deposit
		for (var inv : billing.openInvoices(t.orgId(), lease.flatId()).stream().filter(i -> lease.occupantId().equals(i.occupantId())).toList()) {
			BigDecimal take = inv.balance().min(available.subtract(paidFromDeposit));
			if (take.signum() <= 0) {
				break;
			}
			billing.applyPayment(t.orgId(), inv.id(), take);
			Payment p = new Payment(t.orgId(), "INVOICE", take, "DEPOSIT", t.userId());
			p.invoiceId = inv.id();
			p.flatId = lease.flatId();
			p.occupantId = lease.occupantId();
			p.depositId = dep.id();
			p.note = "Paid from deposit at move-out";
			p.receiptNo = organizations.nextNumber(t.orgId(), "RECEIPT", Money.today());
			payments.save(p);
			paidFromDeposit = paidFromDeposit.add(take);
		}
		BigDecimal refund = available.subtract(paidFromDeposit);
		if (refund.signum() > 0) {
			occupants.depositRefunded(t.orgId(), dep.id(), refund);
			Payment p = new Payment(t.orgId(), "REFUND", refund, refundMode, t.userId());
			p.depositId = dep.id();
			p.flatId = lease.flatId();
			p.occupantId = lease.occupantId();
			p.note = "Deposit refund at move-out";
			p.receiptNo = organizations.nextNumber(t.orgId(), "RECEIPT", Money.today());
			payments.save(p);
		}
		occupants.settleDeposit(t.orgId(), dep.id());
		BigDecimal duesLeft = billing.openInvoices(t.orgId(), lease.flatId()).stream()
			.filter(i -> lease.occupantId().equals(i.occupantId()))
			.map(BillingService.InvoiceInfo::balance)
			.reduce(BigDecimal.ZERO, BigDecimal::add);
		return new Settlement(leaseId, held, dep.deductions(), paidFromDeposit, refund, duesLeft,
				fin.map(BillingService.InvoiceInfo::invoiceNo).orElse(null));
	}

	/** Settlement PDF (P1-OCC AC: deposit, each deduction, dues, refund; balances to ₹0.00). */
	@Transactional(readOnly = true)
	public byte[] settlementPdf(Tenant t, UUID leaseId) {
		var lease = occupants.lease(t.orgId(), leaseId);
		if (!"ENDED".equals(lease.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "LEASE_NOT_ENDED", "Move the occupant out first");
		}
		var dep = occupants.depositOfLease(t.orgId(), leaseId);
		var flat = properties.flatInfo(t.orgId(), lease.flatId());
		var occupant = occupants.occupantInfo(t.orgId(), lease.occupantId());
		var brand = organizations.brand(t.orgId());
		byte[] logo = organizations.logo(brand, t.orgId());
		BigDecimal fromDeposit = payments.sumFromDeposit(dep.id());
		BigDecimal refund = payments.sumRefunds(dep.id());
		BigDecimal held = dep.received();
		List<List<String>> rows = new ArrayList<>();
		rows.add(List.of("Deposit received", Pdf.rs(held)));
		for (var d : dep.deductions()) {
			rows.add(List.of("Deduction: " + d.label(), "- " + Pdf.rs(d.amount())));
		}
		rows.add(List.of("Dues paid from deposit", "- " + Pdf.rs(fromDeposit)));
		rows.add(List.of("Refund to occupant", "- " + Pdf.rs(refund)));
		BigDecimal left = held.subtract(dep.totalDeductions()).subtract(fromDeposit).subtract(refund);
		rows.add(List.of("=Balance", Pdf.rs(left)));
		return Pdf.build(p -> p.title(brand.name(), logo)
			.small("Deposit settlement")
			.facts(List.of(new String[] { "Flat", flat.label() }, new String[] { "Occupant", occupant.name() },
					new String[] { "Lease", Money.date(lease.startDate()) + " – " + Money.date(lease.endedOn()) }))
			.table(List.of("", "Amount"), rows, new float[] { 4, 2 }, 1));
	}

	// --- receipts ---------------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public PaymentInfo payment(UUID orgId, UUID id) {
		return payments.findByIdAndOrgId(id, orgId).orElseThrow(() -> ApiException.notFound("Payment")).info();
	}

	/** P1-PAY-03: receipt PDF, built on request so it is ready as soon as the payment is saved. */
	@Transactional(readOnly = true)
	public byte[] receiptPdf(UUID orgId, UUID id) {
		Payment p = payments.findByIdAndOrgId(id, orgId).orElseThrow(() -> ApiException.notFound("Payment"));
		if (p.receiptNo == null) {
			throw ApiException.notFound("Receipt");
		}
		var brand = organizations.brand(orgId);
		byte[] logo = organizations.logo(brand, orgId);
		var flat = p.flatId == null ? null : properties.flatInfo(orgId, p.flatId);
		String payer = p.occupantId == null ? "—" : occupants.occupantInfo(orgId, p.occupantId).name();
		String forWhat = switch (p.type) {
			case "DEPOSIT" -> "Security deposit";
			case "REFUND" -> "Deposit refund (paid to the occupant)";
			default -> "Invoice " + billing.invoice(orgId, p.invoiceId).invoiceNo();
		};
		boolean reversed = payments.existsByReversesPaymentId(p.id);
		return Pdf.build(pdf -> pdf.title(brand.name(), logo)
			.small("Receipt " + p.receiptNo + (reversed ? "  ·  REVERSED" : ""))
			.facts(List.of(
					new String[] { "Received from", payer },
					new String[] { "Flat", flat == null ? "—" : flat.label() },
					new String[] { "For", forWhat },
					new String[] { "Amount", Pdf.rs(p.amount) },
					new String[] { "Mode", p.mode + (p.reference == null ? "" : " · " + p.reference) },
					new String[] { "Date", Money.date(LocalDate.ofInstant(p.paidAt, Money.IST)) }))
			.small("This is a computer-generated receipt."));
	}

	// --- online payments (Razorpay, P1-PAY-05 / P2-RBL-03) ----------------------------------------

	/**
	 * Records a captured Razorpay payment for one bill once: a webhook retry, the app's verify call and the nightly
	 * reconciliation all find the rows already made for this Razorpay payment id and return them.
	 */
	public Optional<PaymentInfo> recordOnline(UUID orgId, UUID invoiceId, BigDecimal amount, String gatewayPaymentId) {
		return once(gatewayPaymentId, () -> List.of(saveOnline(orgId, invoiceId, Money.round(amount), gatewayPaymentId))).stream().findFirst();
	}

	/**
	 * P2-RBL-01 pay all dues: the amount goes to the occupant's open bills of the flat, oldest due date first, one payment
	 * row (and receipt) per bill. Money left over (bills paid offline meanwhile) is logged for the owner to refund.
	 */
	public List<PaymentInfo> recordOnlineDues(UUID orgId, UUID flatId, UUID occupantId, BigDecimal amount, String gatewayPaymentId) {
		return once(gatewayPaymentId, () -> {
			BigDecimal left = Money.round(amount);
			List<PaymentInfo> out = new ArrayList<>();
			for (var inv : allocate(billing.openInvoices(orgId, flatId).stream().filter(i -> occupantId.equals(i.occupantId())).toList(), left)) {
				out.add(saveOnline(orgId, inv.id(), inv.take(), gatewayPaymentId));
				left = left.subtract(inv.take());
			}
			if (left.signum() > 0) {
				log.error("Online payment {}: {} more than the open bills of flat {}; refund it", gatewayPaymentId, Money.inr(left), flatId);
			}
			return out;
		});
	}

	/**
	 * Deposit paid online (P2-RBL deposit "Pay now"): a DEPOSIT payment that raises deposits.received. Never rent, never
	 * "Paid this year". Recorded once per Razorpay payment id (index payments_gateway_deposit_uq backs the check).
	 */
	public Optional<PaymentInfo> recordOnlineDeposit(UUID orgId, UUID depositId, UUID leaseId, BigDecimal amount, String gatewayPaymentId) {
		return once(gatewayPaymentId, () -> {
			var lease = occupants.lease(orgId, leaseId);
			var dep = occupants.depositOfLease(orgId, leaseId);
			if (!dep.id().equals(depositId)) {
				throw ApiException.notFound("Deposit");
			}
			occupants.depositReceived(orgId, depositId, Money.round(amount));
			Payment p = new Payment(orgId, "DEPOSIT", Money.round(amount), "ONLINE", null);
			p.depositId = depositId;
			p.flatId = lease.flatId();
			p.occupantId = lease.occupantId();
			p.source = "RAZORPAY";
			p.gatewayPaymentId = gatewayPaymentId;
			p.reference = gatewayPaymentId;
			p.receiptNo = organizations.nextNumber(orgId, "RECEIPT", Money.today());
			payments.saveAndFlush(p);
			return List.of(p.info());
		}).stream().findFirst();
	}

	record Allocation(UUID id, BigDecimal take) {
	}

	/** Oldest first: each bill takes min(balance, what is left). Bills come ordered by due date. */
	static List<Allocation> allocate(List<BillingService.InvoiceInfo> openOldestFirst, BigDecimal amount) {
		List<Allocation> out = new ArrayList<>();
		BigDecimal left = amount;
		for (var inv : openOldestFirst) {
			BigDecimal take = inv.balance().min(left);
			if (take.signum() <= 0) {
				break;
			}
			out.add(new Allocation(inv.id(), take));
			left = left.subtract(take);
		}
		return out;
	}

	private List<PaymentInfo> once(String gatewayPaymentId, Supplier<List<PaymentInfo>> create) {
		try {
			return tx.execute(s -> {
				var existing = payments.findByGatewayPaymentId(gatewayPaymentId);
				return existing.isEmpty() ? create.get() : existing.stream().map(Payment::info).toList();
			});
		}
		catch (DataIntegrityViolationException e) {
			return payments.findByGatewayPaymentId(gatewayPaymentId).stream().map(Payment::info).toList(); // a retry raced us
		}
	}

	private PaymentInfo saveOnline(UUID orgId, UUID invoiceId, BigDecimal amount, String gatewayPaymentId) {
		var inv = billing.applyPayment(orgId, invoiceId, amount);
		Payment p = new Payment(orgId, "INVOICE", amount, "ONLINE", null);
		p.invoiceId = inv.id();
		p.flatId = inv.flatId();
		p.occupantId = inv.occupantId();
		p.source = "RAZORPAY";
		p.gatewayPaymentId = gatewayPaymentId;
		p.reference = gatewayPaymentId;
		p.receiptNo = organizations.nextNumber(orgId, "RECEIPT", Money.today());
		payments.saveAndFlush(p);
		events.publishEvent(new PaymentRecorded(orgId, p.id, inv.id(), inv.flatId(), p.amount, p.receiptNo));
		return p.info();
	}

	// --- helpers ---------------------------------------------------------------------------------

	private PaymentInfo idempotent(UUID orgId, String key, Supplier<Payment> create) {
		if (key != null) {
			var existing = payments.findByOrgIdAndIdempotencyKey(orgId, key);
			if (existing.isPresent()) {
				return existing.get().info();
			}
		}
		try {
			return tx.execute(s -> create.get().info());
		}
		catch (DataIntegrityViolationException e) {
			if (key != null) {
				var existing = payments.findByOrgIdAndIdempotencyKey(orgId, key);
				if (existing.isPresent()) {
					return existing.get().info(); // the same request raced itself; first one won
				}
			}
			throw e;
		}
	}

	private static void fill(Payment p, PaymentController.PaymentRequest req, String idempotencyKey) {
		p.reference = req.reference() == null || req.reference().isBlank() ? null : req.reference().trim();
		p.note = req.note() == null || req.note().isBlank() ? null : req.note().trim();
		if (req.paidOn() != null) {
			if (req.paidOn().isAfter(Money.today())) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Payment date cannot be in the future", "paidOn");
			}
			p.paidAt = req.paidOn().equals(Money.today()) ? Instant.now() : req.paidOn().atTime(12, 0).atZone(Money.IST).toInstant();
		}
		p.idempotencyKey = idempotencyKey;
	}

}

interface PaymentRepository extends JpaRepository<Payment, UUID> {

	Optional<Payment> findByIdAndOrgId(UUID id, UUID orgId);

	Optional<Payment> findByOrgIdAndIdempotencyKey(UUID orgId, String idempotencyKey);

	List<Payment> findByGatewayPaymentId(String gatewayPaymentId);

	boolean existsByReversesPaymentId(UUID id);

	@Query("select coalesce(sum(p.amount), 0) from Payment p where p.depositId = :depositId and p.type = 'INVOICE' and p.mode = 'DEPOSIT'")
	BigDecimal sumFromDeposit(UUID depositId);

	@Query("select coalesce(sum(p.amount), 0) from Payment p where p.depositId = :depositId and p.type = 'REFUND'")
	BigDecimal sumRefunds(UUID depositId);

}
