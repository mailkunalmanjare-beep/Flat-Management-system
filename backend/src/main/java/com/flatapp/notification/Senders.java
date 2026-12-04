package com.flatapp.notification;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

/**
 * SMS through Twilio Messaging (ADR-010) and WhatsApp through the Meta Cloud API, with the JDK HTTP client
 * (no SDK dependency). Returns the provider's message id; throws on failure so the queue retries.
 */
@Component
class Senders {

	/** A channel whose keys are missing: not retried, logged as FAILED with this reason. */
	static class NotConfigured extends RuntimeException {

		NotConfigured(String channel) {
			super(channel + " provider is not set up");
		}

	}

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final JsonMapper json;
	private final String twilioSid, twilioToken, twilioService, waToken, waPhoneId, waTemplate;

	Senders(JsonMapper json, @Value("${app.twilio.account-sid}") String twilioSid, @Value("${app.twilio.auth-token}") String twilioToken,
			@Value("${app.twilio.messaging-service-sid}") String twilioService, @Value("${app.whatsapp.token}") String waToken,
			@Value("${app.whatsapp.phone-id}") String waPhoneId,
			@Value("${app.whatsapp.template:flatapp_message}") String waTemplate) {
		this.json = json;
		this.twilioSid = twilioSid;
		this.twilioToken = twilioToken;
		this.twilioService = twilioService;
		this.waToken = waToken;
		this.waPhoneId = waPhoneId;
		this.waTemplate = waTemplate;
	}

	boolean configured(String channel) {
		return switch (channel) {
			case "SMS" -> !twilioSid.isBlank() && !twilioToken.isBlank() && !twilioService.isBlank();
			case "WHATSAPP" -> !waToken.isBlank() && !waPhoneId.isBlank();
			default -> false;
		};
	}

	String send(String channel, String to, String body) throws Exception {
		if (!configured(channel)) {
			throw new NotConfigured(channel);
		}
		return "SMS".equals(channel) ? sms(to, body) : whatsapp(to, body);
	}

	private String sms(String to, String body) throws Exception {
		String form = "To=" + enc(to) + "&MessagingServiceSid=" + enc(twilioService) + "&Body=" + enc(body);
		var req = HttpRequest.newBuilder(URI.create("https://api.twilio.com/2010-04-01/Accounts/" + twilioSid + "/Messages.json"))
			.timeout(Duration.ofSeconds(20))
			.header("Authorization", "Basic " + Base64.getEncoder().encodeToString((twilioSid + ":" + twilioToken).getBytes(StandardCharsets.UTF_8)))
			.header("Content-Type", "application/x-www-form-urlencoded")
			.POST(HttpRequest.BodyPublishers.ofString(form))
			.build();
		return check(http.send(req, HttpResponse.BodyHandlers.ofString()), "sid");
	}

	/**
	 * Business-initiated WhatsApp messages must use a Meta-approved template.
	 * ponytail: one generic utility template "flatapp_message" with {{1}} = the text; add one template per message type when Meta asks.
	 */
	private String whatsapp(String to, String body) throws Exception {
		var payload = json.createObjectNode().put("messaging_product", "whatsapp").put("to", to.replace("+", "")).put("type", "template");
		var t = payload.putObject("template").put("name", waTemplate);
		t.putObject("language").put("code", "en");
		t.putArray("components").addObject().put("type", "body").putArray("parameters").addObject().put("type", "text").put("text", body);
		var req = HttpRequest.newBuilder(URI.create("https://graph.facebook.com/v21.0/" + waPhoneId + "/messages"))
			.timeout(Duration.ofSeconds(20))
			.header("Authorization", "Bearer " + waToken)
			.header("Content-Type", "application/json")
			.POST(HttpRequest.BodyPublishers.ofString(payload.toString()))
			.build();
		var res = http.send(req, HttpResponse.BodyHandlers.ofString());
		if (res.statusCode() / 100 != 2) {
			throw new IllegalStateException("WhatsApp " + res.statusCode() + ": " + res.body());
		}
		return json.readTree(res.body()).path("messages").path(0).path("id").asString(null);
	}

	private String check(HttpResponse<String> res, String idField) {
		if (res.statusCode() / 100 != 2) {
			throw new IllegalStateException("HTTP " + res.statusCode() + ": " + res.body());
		}
		return json.readTree(res.body()).path(idField).asString(null);
	}

	private static String enc(String s) {
		return URLEncoder.encode(s, StandardCharsets.UTF_8);
	}

}
