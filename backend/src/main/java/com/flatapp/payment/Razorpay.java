package com.flatapp.payment;

import java.math.BigDecimal;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Map;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import com.flatapp.common.ApiException;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Razorpay REST calls with the JDK HTTP client (no SDK): payment links, orders, fetch; webhook signature.
 * ponytail: one platform Razorpay account from env; per-owner keys from Supabase Vault (ADR-011) / Route when owners onboard to Razorpay.
 */
@Component
class Razorpay {

	private static final String API = "https://api.razorpay.com/v1";

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final JsonMapper json;
	private final String keyId, keySecret, webhookSecret;

	Razorpay(JsonMapper json, @Value("${app.razorpay.key-id}") String keyId, @Value("${app.razorpay.key-secret}") String keySecret,
			@Value("${app.razorpay.webhook-secret}") String webhookSecret) {
		this.json = json;
		this.keyId = keyId;
		this.keySecret = keySecret;
		this.webhookSecret = webhookSecret;
	}

	boolean configured() {
		return !keyId.isBlank() && !keySecret.isBlank();
	}

	String keyId() {
		return keyId;
	}

	/** Amount in paise, as Razorpay wants it. */
	static long paise(BigDecimal rupees) {
		return rupees.movePointRight(2).longValueExact();
	}

	JsonNode createLink(BigDecimal amount, String description, String referenceId, String phone, Map<String, String> notes) {
		var body = json.createObjectNode()
			.put("amount", paise(amount))
			.put("currency", "INR")
			.put("accept_partial", false)
			.put("description", description)
			.put("reference_id", referenceId);
		if (phone != null) {
			body.putObject("customer").put("contact", phone);
		}
		body.putObject("notify").put("sms", false).put("email", false); // we send the link ourselves (message log + quota)
		var n = body.putObject("notes");
		notes.forEach(n::put);
		return call("POST", "/payment_links", body.toString());
	}

	JsonNode fetchLink(String linkId) {
		return call("GET", "/payment_links/" + linkId, null);
	}

	/** P2-RBL-03: order for web Checkout. */
	JsonNode createOrder(BigDecimal amount, String receipt, Map<String, String> notes) {
		var body = json.createObjectNode().put("amount", paise(amount)).put("currency", "INR").put("receipt", receipt);
		var n = body.putObject("notes");
		notes.forEach(n::put);
		return call("POST", "/orders", body.toString());
	}

	JsonNode fetchPayment(String paymentId) {
		return call("GET", "/payments/" + paymentId, null);
	}

	/** Webhook check: HMAC-SHA256 of the raw body with the webhook secret, constant-time compare. */
	boolean validWebhook(String body, String signature) {
		return !webhookSecret.isBlank() && signature != null && equalsHex(hmac(webhookSecret, body), signature);
	}

	/** Checkout success handler check: HMAC-SHA256(order_id|payment_id) with the key secret. */
	boolean validCheckout(String orderId, String paymentId, String signature) {
		return signature != null && equalsHex(hmac(keySecret, orderId + "|" + paymentId), signature);
	}

	static String hmac(String secret, String data) {
		try {
			Mac mac = Mac.getInstance("HmacSHA256");
			mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
			return HexFormat.of().formatHex(mac.doFinal(data.getBytes(StandardCharsets.UTF_8)));
		}
		catch (Exception e) {
			throw new IllegalStateException(e);
		}
	}

	private static boolean equalsHex(String a, String b) {
		return MessageDigest.isEqual(a.getBytes(StandardCharsets.UTF_8), b.getBytes(StandardCharsets.UTF_8));
	}

	private JsonNode call(String method, String path, String body) {
		if (!configured()) {
			throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PAYMENTS_NOT_CONFIGURED",
					"Online payments are not set up yet. Ask the operator to add the Razorpay keys.");
		}
		try {
			var b = HttpRequest.newBuilder(URI.create(API + path))
				.timeout(Duration.ofSeconds(20))
				.header("Authorization", "Basic " + Base64.getEncoder().encodeToString((keyId + ":" + keySecret).getBytes(StandardCharsets.UTF_8)))
				.header("Content-Type", "application/json");
			b = body == null ? b.GET() : b.method(method, HttpRequest.BodyPublishers.ofString(body));
			var res = http.send(b.build(), HttpResponse.BodyHandlers.ofString());
			if (res.statusCode() / 100 != 2) {
				throw new ApiException(HttpStatus.BAD_GATEWAY, "PAYMENT_GATEWAY_ERROR", "Razorpay did not accept the request. Try again.");
			}
			return json.readTree(res.body());
		}
		catch (ApiException e) {
			throw e;
		}
		catch (Exception e) {
			throw new ApiException(HttpStatus.BAD_GATEWAY, "PAYMENT_GATEWAY_ERROR", "Could not reach Razorpay. Try again.");
		}
	}

}
