package com.flatapp.notification;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

/**
 * SMS through the SMS Gateway for Android cloud server (ADR-031) and WhatsApp through the Meta Cloud API, with the JDK HTTP client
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
	private final SmsGateway sms;
	private final String waToken, waPhoneId, waTemplate;

	Senders(JsonMapper json, SmsGateway sms, @Value("${app.whatsapp.token}") String waToken,
			@Value("${app.whatsapp.phone-id}") String waPhoneId,
			@Value("${app.whatsapp.template:flatapp_message}") String waTemplate) {
		this.json = json;
		this.sms = sms;
		this.waToken = waToken;
		this.waPhoneId = waPhoneId;
		this.waTemplate = waTemplate;
	}

	boolean configured(String channel) {
		return switch (channel) {
			case "SMS" -> sms.configured();
			case "WHATSAPP" -> !waToken.isBlank() && !waPhoneId.isBlank();
			default -> false;
		};
	}

	String send(String channel, String to, String body) throws Exception {
		if (!configured(channel)) {
			throw new NotConfigured(channel);
		}
		return "SMS".equals(channel) ? sms.send(to, body).id() : whatsapp(to, body);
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

}
