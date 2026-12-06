package com.flatapp.payment;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Predicate;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.billing.BillingService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.notification.NotificationService;
import com.flatapp.occupant.OccupantService;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;
import com.flatapp.queue.JobHandler;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Razorpay payment links (P1-PAY-04), webhook (P1-PAY-05), nightly reconciliation, and web Checkout orders (P2-RBL-03).
 * Every path ends in {@link PaymentService#recordOnline}, idempotent on the Razorpay payment id.
 */
@Service
public class OnlinePaymentService {

	private static final Logger log = LoggerFactory.getLogger(OnlinePaymentService.class);

	public record LinkInfo(String url, String status) {
	}

	public record CheckoutOrder(String keyId, String orderId, long amountPaise, String invoiceNo, String description) {
	}

	/** Part payments below this are refused (unless it clears the whole balance). */
	static final BigDecimal MIN_PART = new BigDecimal("500.00");

	private final Razorpay razorpay;
	private final RazorpayAccounts accounts;
	private final LinkRepository links;
	private final PaymentService payments;
	private final BillingService billing;
	private final OccupantService occupants;
	private final PropertyService properties;
	private final OrganizationService organizations;
	private final NotificationService notifications;
	private final JsonMapper json;

	OnlinePaymentService(Razorpay razorpay, RazorpayAccounts accounts, LinkRepository links, PaymentService payments, BillingService billing,
			OccupantService occupants, PropertyService properties, OrganizationService organizations,
			NotificationService notifications, JsonMapper json) {
		this.razorpay = razorpay;
		this.accounts = accounts;
		this.links = links;
		this.payments = payments;
		this.billing = billing;
		this.occupants = occupants;
		this.properties = properties;
		this.organizations = organizations;
		this.notifications = notifications;
		this.json = json;
	}

	/** P1-PAY-04: a link for the invoice balance; optionally sent to the occupant by SMS / WhatsApp. */
	@Transactional
	public LinkInfo createLink(Tenant t, UUID invoiceId, List<String> sendBy) {
		organizations.requireFeature(t.orgId(), "RAZORPAY_LINKS", "Online payment links");
		var inv = billing.invoice(t.orgId(), invoiceId);
		if (!List.of("UNPAID", "PARTIAL", "OVERDUE").contains(inv.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "INVOICE_NOT_PAYABLE", "This invoice has nothing to pay");
		}
		var flat = properties.flatInfo(t.orgId(), inv.flatId());
		var occupant = inv.occupantId() == null ? null : occupants.occupantInfo(t.orgId(), inv.occupantId());
		JsonNode link = razorpay.createLink(accounts.require(t.orgId()), inv.balance(), "Invoice " + inv.invoiceNo() + " · Flat " + flat.number(),
				inv.invoiceNo(), occupant == null ? null : occupant.phone(),
				Map.of("org_id", t.orgId().toString(), "invoice_id", inv.id().toString()));
		PaymentLink pl = new PaymentLink(t.orgId(), inv.id(), link.path("id").asString(), link.path("short_url").asString(), inv.balance());
		links.save(pl);
		if (occupant != null && occupant.phone() != null && sendBy != null) {
			String org = organizations.find(t.orgId()).map(o -> o.getName()).orElse("");
			var msgs = sendBy.stream()
				.map(ch -> new NotificationService.Message(ch, occupant.phone(), "PAYMENT_LINK",
						org + ": pay " + Money.inr(inv.balance()).replace("₹", "Rs ") + " for flat " + flat.number() + " (" + inv.invoiceNo() + ") here: "
								+ pl.shortUrl,
						"INVOICE", inv.id()))
				.toList();
			notifications.sendAll(t.orgId(), msgs);
		}
		return new LinkInfo(pl.shortUrl, pl.status);
	}

	/**
	 * P1-PAY-05: Razorpay webhook of one organization (its own account, ADR-030). Signature checked on the raw body with
	 * that org's webhook secret; unknown events are ignored. Only this verified webhook (or a verified Checkout result)
	 * ever marks a bill paid.
	 */
	public void webhook(UUID orgId, String body, String signature) {
		var keys = accounts.find(orgId);
		if (keys.isEmpty() || !Razorpay.validWebhook(keys.get(), body, signature)) {
			throw new ApiException(HttpStatus.UNAUTHORIZED, "BAD_SIGNATURE", "Invalid signature");
		}
		JsonNode e = json.readTree(body);
		String event = e.path("event").asString("");
		JsonNode payment = e.path("payload").path("payment").path("entity");
		JsonNode notes = switch (event) {
			case "payment_link.paid" -> e.path("payload").path("payment_link").path("entity").path("notes");
			case "payment.captured", "order.paid" -> payment.path("notes");
			default -> null;
		};
		if (notes == null || !orgId.toString().equals(notes.path("org_id").asString())
				|| !"captured".equals(payment.path("status").asString(""))) {
			return;
		}
		record(notes, payment);
		if ("payment_link.paid".equals(event)) {
			links.markPaid(e.path("payload").path("payment_link").path("entity").path("id").asString());
		}
	}

	/** Nightly (03:00 IST): links still open in the last 30 days are re-checked, so a lost webhook is caught by morning. */
	public int reconcile() {
		int fixed = 0;
		for (PaymentLink pl : links.openSince(Instant.now().minusSeconds(30L * 24 * 3600))) {
			try {
				var keys = accounts.find(pl.orgId);
				if (keys.isEmpty()) {
					continue;
				}
				JsonNode link = razorpay.fetchLink(keys.get(), pl.gatewayLinkId);
				String status = link.path("status").asString("");
				if ("paid".equals(status)) {
					for (JsonNode p : link.path("payments")) {
						if ("captured".equals(p.path("status").asString(""))) {
							var full = razorpay.fetchPayment(keys.get(), p.path("payment_id").asString());
							var notes = json.createObjectNode()
								.put("org_id", pl.orgId.toString())
								.put("invoice_id", pl.invoiceId.toString());
							record(notes, full);
							fixed++;
						}
					}
					links.markPaid(pl.gatewayLinkId);
				}
				else if ("expired".equals(status) || "cancelled".equals(status)) {
					links.setStatus(pl.gatewayLinkId, status.toUpperCase());
				}
			}
			catch (RuntimeException ex) {
				log.warn("Reconcile link {} failed: {}", pl.gatewayLinkId, ex.getMessage());
			}
		}
		return fixed;
	}

	/** P2-RBL-03/04: Checkout order for one bill (full balance, or part if the org allows it). Amount checked against the DB. */
	public CheckoutOrder createOrder(UUID orgId, UUID invoiceId, BigDecimal amount) {
		var inv = billing.invoice(orgId, invoiceId);
		if (!List.of("UNPAID", "PARTIAL", "OVERDUE").contains(inv.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "INVOICE_NOT_PAYABLE", "This bill has nothing to pay");
		}
		BigDecimal pay = amountToPay(orgId, inv.balance(), amount);
		var keys = accounts.require(orgId);
		JsonNode order = razorpay.createOrder(keys, pay, inv.invoiceNo(), Map.of("org_id", orgId.toString(), "invoice_id", inv.id().toString()));
		return new CheckoutOrder(keys.keyId(), order.path("id").asString(), Razorpay.paise(pay), inv.invoiceNo(), "Bill " + inv.invoiceNo());
	}

	/**
	 * P2-RBL-01 "Pay now" on Home: one order for the resident's whole balance (or a part), paid into the owner's account.
	 * The verified payment is spread over the resident's open bills, oldest due date first.
	 */
	public CheckoutOrder createDuesOrder(UUID orgId, UUID flatId, UUID occupantId, BigDecimal amount) {
		BigDecimal due = openBills(orgId, flatId, occupantId).stream().map(BillingService.InvoiceInfo::balance)
			.reduce(BigDecimal.ZERO, BigDecimal::add);
		if (due.signum() <= 0) {
			throw new ApiException(HttpStatus.CONFLICT, "INVOICE_NOT_PAYABLE", "Nothing is due");
		}
		BigDecimal pay = amountToPay(orgId, due, amount);
		var keys = accounts.require(orgId);
		JsonNode order = razorpay.createOrder(keys, pay, "DUES-" + flatId.toString().substring(0, 8),
				Map.of("org_id", orgId.toString(), "flat_id", flatId.toString(), "occupant_id", occupantId.toString()));
		return new CheckoutOrder(keys.keyId(), order.path("id").asString(), Razorpay.paise(pay), null, "Rent and bills");
	}

	/** Deposit "Pay now": the unpaid part of this lease's deposit, in full (the server works out the amount). */
	public CheckoutOrder createDepositOrder(UUID orgId, UUID leaseId) {
		var dep = occupants.depositOfLease(orgId, leaseId);
		BigDecimal due = dep.amount().subtract(dep.received());
		if ("SETTLED".equals(dep.status()) || due.signum() <= 0) {
			throw new ApiException(HttpStatus.CONFLICT, "DEPOSIT_PAID", "The deposit is already paid");
		}
		var keys = accounts.require(orgId);
		JsonNode order = razorpay.createOrder(keys, due, "DEP-" + leaseId.toString().substring(0, 8),
				Map.of("org_id", orgId.toString(), "deposit_id", dep.id().toString(), "lease_id", leaseId.toString()));
		return new CheckoutOrder(keys.keyId(), order.path("id").asString(), Razorpay.paise(due), null, "Security deposit");
	}

	/** Full balance when no amount is given; a part needs the org's permission and at least ₹500. */
	BigDecimal amountToPay(UUID orgId, BigDecimal balance, BigDecimal amount) {
		BigDecimal pay = amount == null ? balance : Money.round(amount);
		if (pay.compareTo(balance) > 0 || pay.signum() <= 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_EXCEEDS_DUE", "Enter an amount up to " + Money.inr(balance), "amount");
		}
		if (pay.compareTo(balance) < 0) {
			if (!organizations.settings(orgId).allowPartialPayments()) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "PARTIAL_NOT_ALLOWED", "Pay the full amount of " + Money.inr(balance), "amount");
			}
			if (pay.compareTo(MIN_PART) < 0) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_TOO_SMALL",
						"Pay at least " + Money.inr(MIN_PART) + ", or the full " + Money.inr(balance), "amount");
			}
		}
		return pay;
	}

	private List<BillingService.InvoiceInfo> openBills(UUID orgId, UUID flatId, UUID occupantId) {
		return billing.openInvoices(orgId, flatId).stream().filter(i -> occupantId.equals(i.occupantId())).toList();
	}

	/**
	 * P2-RBL AC "PAID within 5 seconds": the app sends Checkout's result; the signature proves it came from Razorpay.
	 * The webhook may arrive first or later; both end in the same payments (idempotent on the Razorpay payment id).
	 * {@code notesMatch} ties the payment to what the caller may pay (their bill, or their own dues).
	 */
	public List<PaymentService.PaymentInfo> verifyCheckout(UUID orgId, String orderId, String paymentId, String signature,
			Predicate<JsonNode> notesMatch) {
		var keys = accounts.require(orgId);
		if (!Razorpay.validCheckout(keys, orderId, paymentId, signature)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "BAD_SIGNATURE", "Payment could not be verified");
		}
		JsonNode p = razorpay.fetchPayment(keys, paymentId);
		if (!orderId.equals(p.path("order_id").asString()) || !orgId.toString().equals(p.path("notes").path("org_id").asString())
				|| !notesMatch.test(p.path("notes"))) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "BAD_SIGNATURE", "Payment does not match this bill");
		}
		if (!"captured".equals(p.path("status").asString(""))) {
			throw new ApiException(HttpStatus.CONFLICT, "PAYMENT_PENDING", "Payment is still processing. It will show here shortly.");
		}
		return apply(p.path("notes"), p);
	}

	/** One bill (notes.invoice_id), a deposit (notes.deposit_id) or the resident's dues, oldest first (notes.flat_id + occupant_id). */
	private List<PaymentService.PaymentInfo> apply(JsonNode notes, JsonNode payment) {
		UUID orgId = UUID.fromString(notes.path("org_id").asString());
		BigDecimal amount = BigDecimal.valueOf(payment.path("amount").asLong()).movePointLeft(2);
		String id = payment.path("id").asString();
		if (notes.hasNonNull("deposit_id")) {
			return payments.recordOnlineDeposit(orgId, UUID.fromString(notes.path("deposit_id").asString()),
					UUID.fromString(notes.path("lease_id").asString()), amount, id).stream().toList();
		}
		if (notes.hasNonNull("invoice_id")) {
			return payments.recordOnline(orgId, UUID.fromString(notes.path("invoice_id").asString()), amount, id).stream().toList();
		}
		return payments.recordOnlineDues(orgId, UUID.fromString(notes.path("flat_id").asString()),
				UUID.fromString(notes.path("occupant_id").asString()), amount, id);
	}

	/** Settings → Payments: connect the owner's Razorpay account. */
	public RazorpayAccounts.Status razorpayStatus(UUID orgId) {
		return accounts.status(orgId);
	}

	public RazorpayAccounts.Status connectRazorpay(UUID orgId, String keyId, String keySecret, String webhookSecret) {
		return accounts.save(orgId, keyId, keySecret, webhookSecret);
	}

	private void record(JsonNode notes, JsonNode payment) {
		if (!notes.hasNonNull("invoice_id") && !notes.hasNonNull("occupant_id") && !notes.hasNonNull("deposit_id")) {
			return; // e.g. another product's payment on the same account
		}
		try {
			apply(notes, payment);
		}
		catch (ApiException e) {
			// e.g. invoice already paid offline: money arrived twice; keep it visible for the owner to refund
			log.error("Online payment {} not applied: {}", payment.path("id").asString(), e.getMessage());
		}
	}

}

@Entity
@Table(name = "payment_links")
class PaymentLink {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "invoice_id", nullable = false, updatable = false)
	UUID invoiceId;

	@Column(name = "gateway_link_id", nullable = false, updatable = false)
	String gatewayLinkId;

	@Column(name = "short_url", nullable = false, updatable = false)
	String shortUrl;

	@Column(nullable = false, updatable = false, precision = 12, scale = 2)
	BigDecimal amount;

	@Column(nullable = false)
	String status = "CREATED";

	@Column(name = "created_at", insertable = false, updatable = false)
	Instant createdAt;

	protected PaymentLink() {
	}

	PaymentLink(UUID orgId, UUID invoiceId, String gatewayLinkId, String shortUrl, BigDecimal amount) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.invoiceId = invoiceId;
		this.gatewayLinkId = gatewayLinkId;
		this.shortUrl = shortUrl;
		this.amount = amount;
	}

}

@Component
class ReconcileRazorpayJob implements JobHandler {

	private final OnlinePaymentService service;

	ReconcileRazorpayJob(OnlinePaymentService service) {
		this.service = service;
	}

	@Override
	public String type() {
		return "RECONCILE_RAZORPAY";
	}

	@Override
	public void handle(JsonNode message) {
		service.reconcile();
	}

}

interface LinkRepository extends JpaRepository<PaymentLink, UUID> {

	@Query("select l from PaymentLink l where l.status = 'CREATED' and l.createdAt >= :since")
	List<PaymentLink> openSince(Instant since);

	@Transactional
	@org.springframework.data.jpa.repository.Modifying
	@Query("update PaymentLink l set l.status = 'PAID' where l.gatewayLinkId = :id")
	void markPaid(String id);

	@Transactional
	@org.springframework.data.jpa.repository.Modifying
	@Query("update PaymentLink l set l.status = :status where l.gatewayLinkId = :id")
	void setStatus(String id, String status);

}
