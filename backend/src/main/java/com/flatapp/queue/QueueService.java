package com.flatapp.queue;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import com.flatapp.common.ApiException;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Supabase Queues (pgmq) producer + consumer (ADR-013): read vt 60 s, batch 20, delete on success,
 * after 5 reads move to {@code <queue>_dlq}. Super Admin sees and retries the DLQ (P1-OPS-04).
 * ponytail: one polling thread every 5 s; add workers if the notify backlog passes ~1,000.
 */
@Service
@EnableScheduling
public class QueueService {

	private static final Logger log = LoggerFactory.getLogger(QueueService.class);

	static final List<String> QUEUES = List.of("jobs", "notify");

	static final int MAX_READS = 5;

	public record DeadJob(String queue, long id, Instant enqueuedAt, JsonNode message) {
	}

	private final JdbcClient jdbc;
	private final JsonMapper json;
	// lazy: handlers depend on services that send to this queue (bean cycle otherwise)
	private final ObjectProvider<JobHandler> handlerBeans;
	private Map<String, JobHandler> handlers;
	private final boolean enabled;

	QueueService(JdbcClient jdbc, JsonMapper json, ObjectProvider<JobHandler> handlers, @Value("${app.queue.enabled:true}") boolean enabled) {
		this.jdbc = jdbc;
		this.json = json;
		this.handlerBeans = handlers;
		this.enabled = enabled;
	}

	/** Enqueue a message (Spring → Queue → Spring, e.g. one SMS). Joins the caller's transaction. */
	public void send(String queue, Map<String, ?> message) {
		jdbc.sql("select pgmq.send(:q, cast(:m as jsonb))").param("q", queue).param("m", json.writeValueAsString(message)).query().singleValue();
	}

	@Scheduled(fixedDelayString = "${app.queue.poll-ms:5000}", initialDelay = 10_000)
	void poll() {
		if (!enabled) {
			return;
		}
		for (String q : QUEUES) {
			try {
				drain(q);
			}
			catch (RuntimeException e) {
				log.warn("Queue {} poll failed: {}", q, e.getMessage());
			}
		}
	}

	void drain(String queue) {
		var msgs = jdbc.sql("select msg_id, read_ct, message::text as message from pgmq.read(:q, 60, 20)")
			.param("q", queue)
			.query((rs, i) -> new Object[] { rs.getLong("msg_id"), rs.getInt("read_ct"), rs.getString("message") })
			.list();
		for (Object[] m : msgs) {
			long id = (long) m[0];
			int reads = (int) m[1];
			JsonNode body = json.readTree((String) m[2]);
			String type = body.path("type").asString("");
			try {
				if (handlers == null) handlers = handlerBeans.stream().collect(Collectors.toMap(JobHandler::type, Function.identity()));
				JobHandler h = handlers.get(type);
				if (h == null) {
					throw new IllegalStateException("No handler for type '" + type + "'");
				}
				h.handle(body);
				jdbc.sql("select pgmq.delete(:q, :id)").param("q", queue).param("id", id).query().singleValue();
			}
			catch (RuntimeException e) {
				log.error("Job {} #{} failed (read {}/{})", type, id, reads, MAX_READS, e);
				if (reads >= MAX_READS) {
					var dead = json.createObjectNode().put("error", String.valueOf(e.getMessage())).put("type", type);
					dead.set("original", body);
					jdbc.sql("select pgmq.send(:dlq, cast(:m as jsonb))").param("dlq", queue + "_dlq").param("m", dead.toString()).query().singleValue();
					jdbc.sql("select pgmq.archive(:q, :id)").param("q", queue).param("id", id).query().singleValue();
				}
			}
		}
	}

	// --- P1-OPS-04: failed jobs -------------------------------------------------------------------

	public List<DeadJob> deadJobs() {
		return QUEUES.stream().flatMap(q -> jdbc.sql("select msg_id, enqueued_at, message::text from pgmq.q_" + q + "_dlq order by msg_id desc limit 200")
			.query((rs, i) -> new DeadJob(q, rs.getLong(1), rs.getTimestamp(2).toInstant(), json.readTree(rs.getString(3))))
			.list()
			.stream()).toList();
	}

	/** Puts a dead job back on its queue and removes it from the DLQ. */
	public void retry(String queue, long id) {
		if (!QUEUES.contains(queue)) {
			throw ApiException.notFound("Queue");
		}
		String msg = jdbc.sql("select message::text from pgmq.q_" + queue + "_dlq where msg_id = :id")
			.param("id", id)
			.query(String.class)
			.optional()
			.orElseThrow(() -> ApiException.notFound("Job"));
		JsonNode original = json.readTree(msg).path("original");
		if (original.isMissingNode()) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_RETRYABLE", "This job cannot be retried");
		}
		jdbc.sql("select pgmq.send(:q, cast(:m as jsonb))").param("q", queue).param("m", original.toString()).query().singleValue();
		jdbc.sql("select pgmq.delete(:dlq, :id)").param("dlq", queue + "_dlq").param("id", id).query().singleValue();
	}

}
