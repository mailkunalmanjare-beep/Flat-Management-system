package com.flatapp.resident;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import com.flatapp.common.ApiException;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * ADR-033: a resident's Supabase login, made and used only by Spring. Each resident gets an internal email and a
 * password = HMAC(RESIDENT_LOGIN_SECRET, user id): never stored, never sent to the app. The app gets the session.
 */
@Component
public class ResidentLogin {

	/** What the app needs for {@code auth.setSession(refreshToken)}. */
	public record Session(String accessToken, String refreshToken) {
	}

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final JsonMapper json;
	private final String auth, secretKey, loginSecret;

	ResidentLogin(JsonMapper json, @Value("${app.supabase.url}") String supabaseUrl, @Value("${app.supabase.secret-key}") String secretKey,
			@Value("${app.resident-login.secret:}") String loginSecret) {
		this.json = json;
		this.auth = supabaseUrl.replaceAll("/+$", "") + "/auth/v1";
		this.secretKey = secretKey;
		this.loginSecret = loginSecret;
	}

	/** ADR-041: blocks (or unblocks) a login in Supabase Auth, so its session can't be refreshed. Any role. */
	public void setBanned(UUID userId, boolean banned) {
		call("PUT", "/admin/users/" + userId, Map.of("ban_duration", banned ? "876000h" : "none"));
	}

	/**
	 * P1-OPS-09: Supabase emails an owner invite (or, when that login already exists, a sign-in link) that opens
	 * {@code redirectTo} signed in. Throws {@link ApiException} AUTH_ERROR when Supabase refuses or can't send.
	 */
	public void emailOwnerInvite(String email, String name, String redirectTo) {
		String q = "?redirect_to=" + java.net.URLEncoder.encode(redirectTo, StandardCharsets.UTF_8);
		try {
			call("POST", "/invite" + q, Map.of("email", email, "data", Map.of("full_name", name)));
		}
		catch (ApiException e) { // already confirmed (signed in with Google, say): a sign-in link instead
			call("POST", "/otp" + q, Map.of("email", email, "create_user", false));
		}
	}

	void requireConfigured() {
		if (secretKey.isBlank() || loginSecret.isBlank()) {
			throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "LOGIN_NOT_CONFIGURED",
					"Resident sign-in is not set up yet. Ask your owner to contact support.");
		}
	}

	/** A new Supabase user for a resident; returns its id ({@link #signIn} sets its password). */
	UUID create() {
		JsonNode u = call("POST", "/admin/users", Map.of("email", newEmail(), "password", UUID.randomUUID().toString(), "email_confirm", true));
		return UUID.fromString(u.path("id").asString());
	}

	/**
	 * Sets the password (so a changed secret never locks anyone out) and signs in with the password grant.
	 * An account from before ADR-033 (Google / email / SMS code) also gets an internal email.
	 */
	Session signIn(UUID userId) {
		String email = call("GET", "/admin/users/" + userId, null).path("email").asString();
		Map<String, Object> update = new java.util.HashMap<>(Map.of("password", password(userId)));
		if (email == null || !email.endsWith(DOMAIN)) {
			email = newEmail();
			update.put("email", email);
			update.put("email_confirm", true);
		}
		call("PUT", "/admin/users/" + userId, update);
		JsonNode s = call("POST", "/token?grant_type=password", Map.of("email", email, "password", password(userId)));
		return new Session(s.path("access_token").asString(), s.path("refresh_token").asString());
	}

	static final String DOMAIN = "@residents.flatdesk.app";

	private static String newEmail() {
		return "r-" + UUID.randomUUID() + DOMAIN;
	}

	String password(UUID userId) {
		try {
			Mac mac = Mac.getInstance("HmacSHA256");
			mac.init(new SecretKeySpec(loginSecret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
			return HexFormat.of().formatHex(mac.doFinal(userId.toString().getBytes(StandardCharsets.UTF_8)));
		}
		catch (Exception e) {
			throw new IllegalStateException(e);
		}
	}

	private JsonNode call(String method, String path, Map<String, Object> body) {
		try {
			var req = HttpRequest.newBuilder(URI.create(auth + path))
				.timeout(Duration.ofSeconds(15))
				.header("apikey", secretKey)
				.header("Authorization", "Bearer " + secretKey)
				.header("Content-Type", "application/json")
				.method(method, body == null ? HttpRequest.BodyPublishers.noBody() : HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)))
				.build();
			var res = http.send(req, HttpResponse.BodyHandlers.ofString());
			if (res.statusCode() / 100 != 2) {
				throw new IllegalStateException("Auth " + method + " " + path.replaceAll("[0-9a-f-]{36}", "{id}") + " -> " + res.statusCode() + ": " + res.body());
			}
			return json.readTree(res.body());
		}
		catch (ApiException e) {
			throw e;
		}
		catch (Exception e) {
			org.slf4j.LoggerFactory.getLogger(ResidentLogin.class).error("Resident sign-in: {}", e.getMessage());
			throw new ApiException(HttpStatus.BAD_GATEWAY, "AUTH_ERROR", "Sign-in did not respond. Try again.");
		}
	}

}
