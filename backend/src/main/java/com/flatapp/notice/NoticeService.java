package com.flatapp.notice;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import com.flatapp.billing.BillingService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.notification.NotificationService;
import com.flatapp.notification.NotificationService.Message;
import com.flatapp.occupant.OccupantService;
import com.flatapp.payment.PaymentService;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;
import com.flatapp.queue.JobHandler;

import tools.jackson.databind.JsonNode;

/** Notices (P1-NOT-01/02), due reminders (P1-NOT-03/04), payment receipts by SMS. */
@Service
public class NoticeService {

	private static final Logger log = LoggerFactory.getLogger(NoticeService.class);

	private final NoticeRepository notices;
	private final PropertyService properties;
	private final OccupantService occupants;
	private final BillingService billing;
	private final OrganizationService organizations;
	private final NotificationService notifications;

	NoticeService(NoticeRepository notices, PropertyService properties, OccupantService occupants, BillingService billing,
			OrganizationService organizations, NotificationService notifications) {
		this.notices = notices;
		this.properties = properties;
		this.occupants = occupants;
		this.billing = billing;
		this.organizations = organizations;
		this.notifications = notifications;
	}

	/** Saves and publishes a notice; SMS/WhatsApp go to every current occupant with a phone in the audience. */
	@Transactional
	public UUID publish(Tenant t, NoticeController.NoticeRequest req) {
		List<UUID> flats = switch (req.audience()) {
			case "ALL" -> properties.flatIds(t.orgId(), null);
			case "PROPERTY" -> {
				if (req.propertyId() == null) {
					throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose a property", "propertyId");
				}
				properties.requireProperty(t.orgId(), req.propertyId());
				yield properties.flatIds(t.orgId(), req.propertyId());
			}
			default -> {
				if (req.flatIds() == null || req.flatIds().isEmpty()) {
					throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose at least one flat", "flatIds");
				}
				req.flatIds().forEach(f -> properties.flatInfo(t.orgId(), f));
				yield req.flatIds().stream().distinct().toList();
			}
		};
		Notice n = new Notice(t.orgId(), t.userId());
		n.title = req.title().trim();
		n.body = req.body().trim();
		n.audience = req.audience();
		if (req.category() != null) n.category = req.category();
		n.propertyId = "PROPERTY".equals(req.audience()) ? req.propertyId() : null;
		n.channels = req.channels().stream().distinct().toArray(String[]::new);
		n.publishedAt = Instant.now();
		notices.saveAndFlush(n);
		for (UUID f : flats) {
			notices.addTarget(n.id, f, t.orgId());
		}
		List<Message> out = new ArrayList<>();
		String text = n.title + ": " + n.body;
		for (String ch : n.channels) {
			if ("PUSH".equals(ch)) {
				continue; // P2-ADM-05: residents see notices in the app feed; push comes with the resident app
			}
			for (UUID f : flats) {
				for (var o : occupants.currentOccupants(t.orgId(), f)) {
					if (o.phone() != null) {
						out.add(new Message(ch, o.phone(), "NOTICE", text, "NOTICE", n.id));
					}
				}
			}
		}
		notifications.sendAll(t.orgId(), out);
		return n.id;
	}

	@Transactional
	public void remove(Tenant t, UUID id) {
		notices.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Notice")).deletedAt = Instant.now();
	}

	/** The flat's own reminder days when it has them, else the organization's (P1-NOT-04). */
	static List<Integer> reminderDays(List<Integer> org, List<Integer> flat) {
		return flat == null || flat.isEmpty() ? org : flat;
	}

	/**
	 * Daily 09:00 IST: for each day from 30 before to 30 after the due date, unpaid invoices due on that day get one
	 * SMS when that day is one of the flat's reminder days (its own, else the organization's). Unique per
	 * invoice + offset, so a second run sends nothing.
	 */
	public int sendDueReminders() {
		int sent = 0;
		for (UUID orgId : organizations.activeOrgsWithFeature("REMINDERS")) {
			var s = organizations.settings(orgId);
			if (!s.remindersEnabled()) {
				continue;
			}
			String org = organizations.find(orgId).map(o -> o.getName()).orElse("");
			// ponytail: 61 small indexed queries per org a day; one ranged query if orgs grow into the thousands
			for (int offset = -30; offset <= 30; offset++) {
				for (var inv : billing.unpaidDueOn(orgId, Money.today().minusDays(offset))) {
					var flat = properties.flatInfo(orgId, inv.flatId());
					if (!flat.remindersEnabled() || inv.occupantId() == null || !reminderDays(s.reminderOffsets(), flat.reminderOffsets()).contains(offset)) {
						continue;
					}
					var o = occupants.occupantInfo(orgId, inv.occupantId());
					if (o.phone() == null || !"ACTIVE".equals(o.status())) {
						continue;
					}
					String when = offset < 0 ? "is due on " + Money.date(inv.dueDate()) : offset == 0 ? "is due today" : "was due on " + Money.date(inv.dueDate());
					String body = org + ": " + Money.inr(inv.balance()).replace("₹", "Rs ") + " for flat " + flat.number() + " (" + inv.invoiceNo()
							+ ") " + when + ". Please pay to avoid a late fee.";
					if (notifications.sendAuto(orgId, new Message("SMS", o.phone(), "REMINDER_" + offset, body, "INVOICE", inv.id()))) {
						sent++;
					}
				}
			}
		}
		return sent;
	}

	/** SMS receipt after a payment commits (best effort; counts toward the quota). */
	@TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
	void onPayment(PaymentService.PaymentRecorded e) {
		try {
			if (!organizations.hasFeature(e.orgId(), "REMINDERS")) {
				return;
			}
			var inv = billing.invoice(e.orgId(), e.invoiceId());
			if (inv.occupantId() == null) {
				return;
			}
			var o = occupants.occupantInfo(e.orgId(), inv.occupantId());
			if (o.phone() == null) {
				return;
			}
			String org = organizations.find(e.orgId()).map(x -> x.getName()).orElse("");
			notifications.sendAuto(e.orgId(), new Message("SMS", o.phone(), "RECEIPT",
					org + ": received " + Money.inr(e.amount()).replace("₹", "Rs ") + " for " + inv.invoiceNo() + ". Receipt " + e.receiptNo()
							+ ". Balance " + Money.inr(inv.balance()).replace("₹", "Rs ") + ".",
					"PAYMENT", e.paymentId()));
		}
		catch (RuntimeException ex) {
			log.warn("Receipt SMS skipped for payment {}: {}", e.paymentId(), ex.getMessage());
		}
	}

}

@Component
class DueRemindersJob implements JobHandler {

	private final NoticeService service;

	DueRemindersJob(NoticeService service) {
		this.service = service;
	}

	@Override
	public String type() {
		return "SEND_REMINDERS";
	}

	@Override
	public void handle(JsonNode message) {
		service.sendDueReminders();
	}

}

interface NoticeRepository extends JpaRepository<Notice, UUID> {

	@Query("select n from Notice n where n.id = :id and n.orgId = :orgId and n.deletedAt is null")
	java.util.Optional<Notice> findLive(UUID id, UUID orgId);

	@Modifying
	@Query(value = "insert into notice_targets (notice_id, flat_id, org_id) values (:noticeId, :flatId, :orgId) on conflict do nothing",
			nativeQuery = true)
	void addTarget(UUID noticeId, UUID flatId, UUID orgId);

}
