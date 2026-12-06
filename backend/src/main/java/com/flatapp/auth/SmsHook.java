package com.flatapp.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Base64;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.notification.SmsGateway;

import tools.jackson.databind.json.JsonMapper;

/**
 * Phone sign-in (P2-RES-02, ADR-031). Supabase Auth makes the 6-digit code, stores only its hash, enforces expiry, attempts,
 * one-time use and per-IP limits, and starts the session on verify. Its "Send SMS" hook calls this endpoint to deliver the
 * code; we send it through the SMS gateway. The call is trusted only with a valid Standard Webhooks signature
 * (HMAC-SHA256 with SUPABASE_SMS_HOOK_SECRET, timestamp within 5 minutes). The code is never logged or returned.
 */
@Component
class SmsHook {

	private static final Logger log = LoggerFactory.getLogger(SmsHook.class);
	static final Duration TOLERANCE = Duration.ofMinutes(5);
	/** Extra guard per phone on top of Supabase's own limits (OTP_RESEND_COOLDOWN_SECONDS, OTP_MAX_REQUESTS_PER_HOUR). */
	private final Duration cooldown;
	private final int perHour;

	record Result(int status, String message) {

		boolean ok() {
			return status == 200;
		}

	}

	private final SmsGateway gateway;
	private final JsonMapper json;
	private final byte[] secret;
	private final String appName;
	private final Clock clock;
	// ponytail: in-memory per-phone window, fine for one API instance; move to a table if the API scales out
	private final Map<String, Deque<Instant>> sent = new ConcurrentHashMap<>();

	@Autowired
	SmsHook(SmsGateway gateway, JsonMapper json, @Value("${app.sms-hook.secret:}") String secret,
			@Value("${app.sms-hook.app-name:FlatDesk}") String appName, @Value("${app.sms-hook.cooldown-seconds:60}") int cooldownSeconds,
			@Value("${app.sms-hook.max-per-hour:5}") int perHour) {
		this(gateway, json, secret, appName, Clock.systemUTC(), Duration.ofSeconds(cooldownSeconds), perHour);
	}

	SmsHook(SmsGateway gateway, JsonMapper json, String secret, String appName, Clock clock, Duration cooldown, int perHour) {
		this.cooldown = cooldown;
		this.perHour = perHour;
		this.gateway = gateway;
		this.json = json;
		this.secret = decode(secret);
		this.appName = appName;
		this.clock = clock;
		if (this.secret == null) {
			log.warn("SUPABASE_SMS_HOOK_SECRET is not set: phone sign-in codes will be refused");
		}
	}

	/** "v1,whsec_<base64>" (as Supabase shows it) or "whsec_<base64>" → key bytes; null when missing or malformed. */
	private static byte[] decode(String s) {
		if (s == null || s.isBlank()) {
			return null;
		}
		String b64 = s.trim().replaceFirst("^v1,", "").replaceFirst("^whsec_", "");
		try {
			return Base64.getDecoder().decode(b64);
		}
		catch (IllegalArgumentException e) {
			return null;
		}
	}

	Result handle(String id, String timestamp, String signatures, String body) {
		if (secret == null) {
			log.error("Send-SMS hook called but SUPABASE_SMS_HOOK_SECRET is not set");
			return new Result(503, "Sign-in by SMS is not available right now.");
		}
		if (!validSignature(id, timestamp, signatures, body)) {
			log.warn("Send-SMS hook: bad or stale signature (webhook-id {})", id);
			return new Result(401, "Invalid signature");
		}
		var payload = json.readTree(body);
		String phone = SmsGateway.e164(payload.path("user").path("phone").asString(null));
		String code = payload.path("sms").path("otp").asString("");
		if (phone == null || !code.matches("\\d{4,10}")) {
			return new Result(400, "Enter a valid mobile number with country code.");
		}
		if (!allow(phone)) {
			return new Result(429, "Too many codes requested. Wait a minute and try again.");
		}
		try {
			gateway.send(phone, "Your " + appName + " verification code is " + code + ". Do not share it with anyone.");
			return new Result(200, null);
		}
		catch (SmsGateway.NotConfigured | SmsGateway.SendFailed e) {
			log.error("Send-SMS hook: code not sent to {}: {}", mask(phone), e.getMessage());
			return new Result(502, "We could not send the code. Try again in a few minutes.");
		}
	}

	/** Standard Webhooks: base64(HMAC-SHA256(key, id + "." + timestamp + "." + body)) among the space-separated "v1,<sig>". */
	boolean validSignature(String id, String timestamp, String signatures, String body) {
		if (id == null || timestamp == null || signatures == null) {
			return false;
		}
		long ts;
		try {
			ts = Long.parseLong(timestamp);
		}
		catch (NumberFormatException e) {
			return false;
		}
		if (Duration.between(Instant.ofEpochSecond(ts), clock.instant()).abs().compareTo(TOLERANCE) > 0) {
			return false; // replayed or badly skewed
		}
		byte[] expected = Base64.getEncoder().encode(hmac(id + "." + timestamp + "." + body));
		for (String part : signatures.trim().split(" ")) {
			if (part.startsWith("v1,") && MessageDigest.isEqual(expected, part.substring(3).getBytes(StandardCharsets.UTF_8))) {
				return true;
			}
		}
		return false;
	}

	private byte[] hmac(String data) {
		try {
			Mac mac = Mac.getInstance("HmacSHA256");
			mac.init(new SecretKeySpec(secret, "HmacSHA256"));
			return mac.doFinal(data.getBytes(StandardCharsets.UTF_8));
		}
		catch (Exception e) {
			throw new IllegalStateException(e);
		}
	}

	private boolean allow(String phone) {
		Instant now = clock.instant();
		Deque<Instant> q = sent.computeIfAbsent(phone, k -> new ArrayDeque<>());
		synchronized (q) {
			while (!q.isEmpty() && q.peekFirst().isBefore(now.minus(Duration.ofHours(1)))) {
				q.pollFirst();
			}
			if (q.size() >= perHour || (!q.isEmpty() && q.peekLast().plus(cooldown).isAfter(now))) {
				return false;
			}
			q.addLast(now);
			return true;
		}
	}

	/** "+9198******10" for logs. */
	static String mask(String phone) {
		return phone.length() < 7 ? "***" : phone.substring(0, 5) + "*".repeat(phone.length() - 7) + phone.substring(phone.length() - 2);
	}

}

/** Public route (SecurityConfig permits /api/v1/webhooks/**): Supabase Auth → Send SMS hook. */
@RestController
class SmsHookController {

	private final SmsHook hook;

	SmsHookController(SmsHook hook) {
		this.hook = hook;
	}

	/** Supabase expects 200 with {} on success, or {"error":{"http_code","message"}}; the message may reach the app. */
	@PostMapping("/api/v1/webhooks/supabase/send-sms")
	ResponseEntity<Object> sendSms(@RequestBody String body, @RequestHeader(name = "webhook-id", required = false) String id,
			@RequestHeader(name = "webhook-timestamp", required = false) String timestamp,
			@RequestHeader(name = "webhook-signature", required = false) String signature) {
		var r = hook.handle(id, timestamp, signature, body);
		return r.ok() ? ResponseEntity.ok(Map.of())
				: ResponseEntity.status(HttpStatus.valueOf(r.status())).body(Map.of("error", Map.of("http_code", r.status(), "message", r.message())));
	}

}
