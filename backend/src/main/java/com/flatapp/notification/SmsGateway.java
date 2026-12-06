package com.flatapp.notification;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;
import java.util.regex.Pattern;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

/**
 * All SMS (OTP codes, reminders, payment links, invites) through the SMS Gateway for Android cloud server (ADR-031):
 * {@code POST ${SMS_GATEWAY_URL}} with HTTP Basic auth and {@code {"phoneNumbers":[…],"textMessage":{"text":…}}}.
 * Server-side only: the URL, username and password come from environment variables and are never logged or returned.
 * A 2xx answer means the gateway <em>accepted</em> the message (state usually "Pending"), not that it was delivered.
 */
@Component
public class SmsGateway {

	private static final Logger log = LoggerFactory.getLogger(SmsGateway.class);
	private static final Pattern E164 = Pattern.compile("^\\+[1-9]\\d{7,14}$");

	/** Required configuration is missing: nothing is sent, and callers must not report success. */
	public static class NotConfigured extends RuntimeException {

		NotConfigured(String what) {
			super("SMS gateway is not configured: " + what + " is missing");
		}

	}

	/** The gateway refused, timed out or could not be reached. The message is safe to log (no secrets, no SMS text). */
	public static class SendFailed extends RuntimeException {

		private final boolean retryable;

		SendFailed(String message, boolean retryable) {
			super(message);
			this.retryable = retryable;
		}

		public boolean retryable() {
			return retryable;
		}

	}

	/** Accepted by the gateway for sending; {@code state} is the gateway's, e.g. "Pending". */
	public record Accepted(String id, String state) {
	}

	private final JsonMapper json;
	private final String url, username, password;
	private final HttpClient http;
	private final Duration timeout;

	SmsGateway(JsonMapper json, @Value("${app.sms-gateway.url:}") String url, @Value("${app.sms-gateway.username:}") String username,
			@Value("${app.sms-gateway.password:}") String password, @Value("${app.sms-gateway.timeout-ms:10000}") long timeoutMs) {
		this.json = json;
		this.url = url.trim();
		this.username = username;
		this.password = password;
		this.timeout = Duration.ofMillis(timeoutMs);
		this.http = HttpClient.newBuilder().connectTimeout(timeout).build();
		if (!configured()) {
			log.warn("SMS gateway not configured ({}); SMS and phone sign-in codes will fail until it is set", missing());
		}
	}

	public boolean configured() {
		return missing() == null;
	}

	private String missing() {
		if (url.isBlank()) {
			return "SMS_GATEWAY_URL";
		}
		if (username.isBlank()) {
			return "SMS_GATEWAY_USERNAME";
		}
		if (password.isBlank()) {
			return "SMS_GATEWAY_PASSWORD";
		}
		URI u = URI.create(url);
		boolean local = "localhost".equals(u.getHost()) || "127.0.0.1".equals(u.getHost());
		// credentials go in a header: only over HTTPS (plain HTTP allowed for a loopback test server)
		return "https".equals(u.getScheme()) || ("http".equals(u.getScheme()) && local) ? null : "an https:// SMS_GATEWAY_URL";
	}

	/** E.164 ("+919876543210"), from "+91 98765-43210", "919876543210" (Supabase sends no '+') etc.; null when invalid. */
	public static String e164(String phone) {
		if (phone == null) {
			return null;
		}
		String p = phone.replaceAll("[\\s()-]", "");
		p = p.startsWith("+") ? p : "+" + p;
		return E164.matcher(p).matches() ? p : null;
	}

	public Accepted send(String phone, String text) {
		String m = missing();
		if (m != null) {
			throw new NotConfigured(m);
		}
		String to = e164(phone);
		if (to == null) {
			throw new IllegalArgumentException("Phone number is not in E.164 format");
		}
		var body = json.createObjectNode();
		body.putArray("phoneNumbers").add(to);
		body.putObject("textMessage").put("text", text);
		var req = HttpRequest.newBuilder(URI.create(url))
			.timeout(timeout)
			.header("Authorization", "Basic " + Base64.getEncoder().encodeToString((username + ":" + password).getBytes(StandardCharsets.UTF_8)))
			.header("Content-Type", "application/json")
			.POST(HttpRequest.BodyPublishers.ofString(body.toString()))
			.build();
		HttpResponse<String> res;
		try {
			res = http.send(req, HttpResponse.BodyHandlers.ofString());
		}
		catch (HttpTimeoutException e) {
			throw new SendFailed("SMS gateway timed out", true);
		}
		catch (InterruptedException e) {
			Thread.currentThread().interrupt();
			throw new SendFailed("SMS gateway call interrupted", true);
		}
		catch (Exception e) {
			throw new SendFailed("SMS gateway unreachable (" + e.getClass().getSimpleName() + ")", true);
		}
		int s = res.statusCode();
		if (s == 401 || s == 403) {
			throw new SendFailed("SMS gateway rejected the credentials (HTTP " + s + ")", false);
		}
		if (s / 100 != 2) {
			throw new SendFailed("SMS gateway answered HTTP " + s, s >= 500 || s == 429); // body not logged: it may echo the text
		}
		String id = null, state = null;
		try {
			var r = json.readTree(res.body());
			id = r.path("id").asString(null);
			state = r.path("state").asString(null);
		}
		catch (RuntimeException e) {
			// accepted but no JSON body: keep going without an id
		}
		log.info("SMS accepted by gateway id={} state={}", id, state);
		return new Accepted(id, state);
	}

}
