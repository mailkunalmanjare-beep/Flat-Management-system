package com.flatapp.notification;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.platform.OrganizationService;
import com.flatapp.queue.JobHandler;
import com.flatapp.queue.QueueService;

import tools.jackson.databind.JsonNode;

/**
 * SMS / WhatsApp sending with a message log (P1-NOT-02, 05) and a monthly quota per plan (P1-NOT-06).
 * A send = a QUEUED log row + a {@code notify} queue message; the queue worker sends and retries up to 5 times.
 */
@Service
public class NotificationService {

	private static final Logger log = LoggerFactory.getLogger(NotificationService.class);

	/** One outgoing message. */
	public record Message(String channel, String recipient, String template, String body, String relatedType, UUID relatedId) {
	}

	private final MessageLogRepository logs;
	private final OrganizationService organizations;
	private final QueueService queue;
	private final Senders senders;
	private final TransactionTemplate newTx;

	NotificationService(MessageLogRepository logs, OrganizationService organizations, QueueService queue, Senders senders,
			PlatformTransactionManager txm) {
		this.logs = logs;
		this.organizations = organizations;
		this.queue = queue;
		this.senders = senders;
		this.newTx = new TransactionTemplate(txm);
		this.newTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
	}

	/** Messages left this month on the org's plan (SMS + WhatsApp count; push is free). */
	@Transactional(readOnly = true)
	public int remainingQuota(UUID orgId) {
		LocalDate first = Money.today().withDayOfMonth(1);
		long used = logs.countPaid(orgId, first.atStartOfDay(Money.IST).toOffsetDateTime());
		return (int) Math.max(0, organizations.monthlyMessages(orgId) - used);
	}

	/**
	 * Admin-initiated batch (notice): all or nothing — if the batch is bigger than the quota left,
	 * nothing is sent and the admin sees how many are left (P1-NOT-06 AC).
	 */
	@Transactional
	public int sendAll(UUID orgId, List<Message> messages) {
		long paid = messages.stream().filter(m -> !"PUSH".equals(m.channel())).count();
		int left = remainingQuota(orgId);
		if (paid > left) {
			throw new ApiException(HttpStatus.FORBIDDEN, "MESSAGE_QUOTA_EXCEEDED",
					"This needs " + paid + " messages but only " + left + " are left this month on your plan. Upgrade your plan or buy a message pack.");
		}
		messages.forEach(m -> enqueue(orgId, m));
		return messages.size();
	}

	/**
	 * Automatic message (reminder, receipt): best effort in its own transaction. Over quota or a duplicate
	 * (same reminder twice) is logged/skipped, never thrown at the caller.
	 */
	public boolean sendAuto(UUID orgId, Message m) {
		try {
			return Boolean.TRUE.equals(newTx.execute(s -> {
				if (!"PUSH".equals(m.channel()) && remainingQuota(orgId) <= 0) {
					MessageLog l = new MessageLog(orgId, m.channel(), m.recipient(), m.template(), m.body(), m.relatedType(), m.relatedId());
					l.status = "FAILED";
					l.error = "Monthly message quota used up";
					logs.save(l);
					return false;
				}
				enqueue(orgId, m);
				return true;
			}));
		}
		catch (DataIntegrityViolationException e) {
			return false; // message_logs_reminder_uq: this reminder was already sent
		}
	}

	private void enqueue(UUID orgId, Message m) {
		MessageLog l = logs.saveAndFlush(new MessageLog(orgId, m.channel(), m.recipient(), m.template(), m.body(), m.relatedType(), m.relatedId()));
		queue.send("notify", Map.of("type", "SEND_MESSAGE", "id", l.id.toString()));
	}

	/**
	 * Queue worker: one attempt, committed. Returns an error to retry (the job then throws, so pgmq shows it again);
	 * FAILED on the 5th attempt or when the channel is not set up.
	 */
	@Transactional
	String deliver(UUID logId) {
		MessageLog l = logs.findById(logId).orElse(null);
		if (l == null || !"QUEUED".equals(l.status)) {
			return null;
		}
		l.attempts++;
		try {
			l.providerMsgId = senders.send(l.channel, l.recipient, l.body);
			l.status = "SENT";
			l.error = null;
		}
		catch (Senders.NotConfigured | SmsGateway.NotConfigured e) {
			l.status = "FAILED";
			l.error = e.getMessage();
		}
		catch (SmsGateway.SendFailed e) {
			l.error = e.getMessage();
			if (!e.retryable() || l.attempts >= 5) {
				l.status = "FAILED"; // e.g. wrong gateway credentials: retrying cannot help
				log.warn("Message {} failed: {}", l.id, e.getMessage());
			}
			else {
				return l.error;
			}
		}
		catch (Exception e) {
			l.error = String.valueOf(e.getMessage());
			if (l.attempts >= 5) {
				l.status = "FAILED";
				log.warn("Message {} failed after 5 attempts: {}", l.id, e.getMessage());
			}
			else {
				return l.error;
			}
		}
		return null;
	}

}

/** {@code notify} queue → {@link NotificationService#deliver}. */
@Component
class SendMessageJob implements JobHandler {

	private final NotificationService service;

	SendMessageJob(NotificationService service) {
		this.service = service;
	}

	@Override
	public String type() {
		return "SEND_MESSAGE";
	}

	@Override
	public void handle(JsonNode message) {
		String retry = service.deliver(UUID.fromString(message.path("id").asString()));
		if (retry != null) {
			throw new IllegalStateException("Send failed, will retry: " + retry);
		}
	}

}

interface MessageLogRepository extends JpaRepository<MessageLog, UUID> {

	@Query(value = """
			select count(*) from message_logs where org_id = :orgId and channel in ('SMS','WHATSAPP')
			and created_at >= :since and not (status = 'FAILED' and attempts = 0)""", nativeQuery = true)
	long countPaid(UUID orgId, OffsetDateTime since);

}
