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

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import com.flatapp.common.ApiException;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Razorpay REST calls with the JDK HTTP client (no SDK): payment links, orders, fetch; webhook signature.
 * Every call uses the organization's own keys (ADR-030), so the money lands in the owner's Razorpay account.
 */
@Component
class Razorpay {

	/** One owner's Razorpay account: key id/secret from the dashboard, and the secret of the webhook they created. */
	record Keys(String keyId, String keySecret, String webhookSecret) {
	}

	private static final String API = "https://api.razorpay.com/v1";

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final JsonMapper json;

	Razorpay(JsonMapper json) {
		this.json = json;
	}

	/** Amount in paise, as Razorpay wants it. */
	static long paise(BigDecimal rupees) {
		return rupees.movePointRight(2).longValueExact();
	}

	JsonNode createLink(Keys k, BigDecimal amount, String description, String referenceId, String phone, Map<String, String> notes) {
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
		return call(k, "POST", "/payment_links", body.toString());
	}

	JsonNode fetchLink(Keys k, String linkId) {
		return call(k, "GET", "/payment_links/" + linkId, null);
	}

	/** P2-RBL-03: order for web Checkout. */
	JsonNode createOrder(Keys k, BigDecimal amount, String receipt, Map<String, String> notes) {
		var body = json.createObjectNode().put("amount", paise(amount)).put("currency", "INR").put("receipt", receipt);
		var n = body.putObject("notes");
		notes.forEach(n::put);
		return call(k, "POST", "/orders", body.toString());
	}

	JsonNode fetchPayment(Keys k, String paymentId) {
		return call(k, "GET", "/payments/" + paymentId, null);
	}

	/** True when Razorpay accepts the key id + secret (checked when the owner saves them). */
	boolean keysWork(Keys k) {
		try {
			call(k, "GET", "/orders?count=1", null);
			return true;
		}
		catch (ApiException e) {
			return false;
		}
	}

	/** Webhook check: HMAC-SHA256 of the raw body with the webhook secret, constant-time compare. */
	static boolean validWebhook(Keys k, String body, String signature) {
		return k.webhookSecret() != null && !k.webhookSecret().isBlank() && signature != null
				&& equalsHex(hmac(k.webhookSecret(), body), signature);
	}

	/** Checkout success handler check: HMAC-SHA256(order_id|payment_id) with the key secret. */
	static boolean validCheckout(Keys k, String orderId, String paymentId, String signature) {
		return signature != null && equalsHex(hmac(k.keySecret(), orderId + "|" + paymentId), signature);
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

	private JsonNode call(Keys k, String method, String path, String body) {
		try {
			var b = HttpRequest.newBuilder(URI.create(API + path))
				.timeout(Duration.ofSeconds(20))
				.header("Authorization", "Basic " + Base64.getEncoder().encodeToString((k.keyId() + ":" + k.keySecret()).getBytes(StandardCharsets.UTF_8)))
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
