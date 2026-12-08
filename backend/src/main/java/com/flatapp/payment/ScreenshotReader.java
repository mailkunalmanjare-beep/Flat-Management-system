package com.flatapp.payment;

import java.math.BigDecimal;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Base64;
import java.util.function.Function;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

/**
 * ADR-038: OpenAI reads a UPI payment screenshot (status, UTR, amount, date, payee). Advisory only: the owner still
 * approves. Never throws: no key, a timeout or an odd answer gives {@link Read#failed()}. The key is never logged.
 */
@Component
public class ScreenshotReader {

	private static final Logger log = LoggerFactory.getLogger(ScreenshotReader.class);

	public record Read(boolean ok, String status, String utr, BigDecimal amount, String paidAt, String payeeUpi, String payeeName, String app) {

		static Read failed() {
			return new Read(false, "UNKNOWN", null, null, null, null, null, null);
		}
	}

	static final String PROMPT = """
			Read this UPI payment screenshot (GPay, PhonePe, Paytm, BHIM or a bank app). Return only what is clearly visible; use null when \
			unsure. status: SUCCESS when it shows the payment completed/successful, FAILED or PENDING when it says so, UNKNOWN when it is \
			not a payment screen. utr: the 12-digit UPI reference / UTR / UPI transaction ID (digits only). amount: rupees as a number. \
			paidAt: date and time as ISO-8601 (yyyy-MM-ddTHH:mm) if shown. payeeUpi: the UPI ID paid to. payeeName: the name paid to. \
			app: the app name.""";

	private final JsonMapper json;
	private final String apiKey, model;
	private final Function<String, String> post;

	@Autowired
	ScreenshotReader(JsonMapper json, @Value("${app.openai.api-key:}") String apiKey, @Value("${app.openai.model:gpt-4o-mini}") String model) {
		this(json, apiKey, model, null);
	}

	/** Test seam: [post] gets the request body and returns OpenAI's response body. */
	ScreenshotReader(JsonMapper json, String apiKey, String model, Function<String, String> post) {
		this.json = json;
		this.apiKey = apiKey == null ? "" : apiKey.trim();
		this.model = model;
		HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
		this.post = post != null ? post : body -> {
			try {
				var res = http.send(HttpRequest.newBuilder(URI.create("https://api.openai.com/v1/chat/completions"))
					.timeout(Duration.ofSeconds(25)).header("Authorization", "Bearer " + this.apiKey)
					.header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(body)).build(),
						HttpResponse.BodyHandlers.ofString());
				if (res.statusCode() / 100 != 2) {
					log.warn("OpenAI screenshot read failed: HTTP {}", res.statusCode());
					return null;
				}
				return res.body();
			}
			catch (Exception e) {
				log.warn("OpenAI screenshot read failed: {}", e.getClass().getSimpleName());
				return null;
			}
		};
	}

	public boolean enabled() {
		return !apiKey.isEmpty();
	}

	public Read read(byte[] image, String contentType) {
		if (!enabled() || image == null || image.length == 0) {
			return Read.failed();
		}
		try {
			String body = post.apply(request(image, contentType));
			return body == null ? Read.failed() : parse(body);
		}
		catch (RuntimeException e) {
			log.warn("OpenAI screenshot read failed: {}", e.getClass().getSimpleName());
			return Read.failed();
		}
	}

	String request(byte[] image, String contentType) {
		ObjectNode req = json.createObjectNode().put("model", model).put("temperature", 0);
		var content = req.putArray("messages").addObject().put("role", "user").putArray("content");
		content.addObject().put("type", "text").put("text", PROMPT);
		content.addObject().put("type", "image_url").putObject("image_url")
			.put("url", "data:" + contentType + ";base64," + Base64.getEncoder().encodeToString(image)).put("detail", "high");
		ObjectNode schema = req.putObject("response_format").put("type", "json_schema").putObject("json_schema")
			.put("name", "upi_payment").put("strict", true).putObject("schema").put("type", "object").put("additionalProperties", false);
		ObjectNode props = schema.putObject("properties");
		props.putObject("status").putArray("enum").add("SUCCESS").add("FAILED").add("PENDING").add("UNKNOWN");
		for (String f : new String[] { "utr", "paidAt", "payeeUpi", "payeeName", "app" }) {
			props.putObject(f).putArray("type").add("string").add("null");
		}
		props.putObject("amount").putArray("type").add("number").add("null");
		var required = schema.putArray("required");
		for (String f : new String[] { "status", "utr", "amount", "paidAt", "payeeUpi", "payeeName", "app" }) {
			required.add(f);
		}
		return json.writeValueAsString(req);
	}

	Read parse(String responseBody) {
		JsonNode content = json.readTree(responseBody).path("choices").path(0).path("message").path("content");
		if (!content.isString()) {
			return Read.failed();
		}
		JsonNode r = json.readTree(content.asString());
		String status = text(r, "status");
		String utr = text(r, "utr");
		utr = utr == null ? null : utr.replaceAll("\s", "");
		if (utr != null && !utr.matches("[0-9]{12}")) {
			utr = null;
		}
		BigDecimal amount = r.path("amount").isNumber() ? r.path("amount").decimalValue() : null;
		boolean ok = status != null && !"UNKNOWN".equals(status) && (utr != null || amount != null);
		return new Read(ok, status == null ? "UNKNOWN" : status, utr, amount, text(r, "paidAt"), text(r, "payeeUpi"), text(r, "payeeName"),
				text(r, "app"));
	}

	private static String text(JsonNode n, String field) {
		JsonNode v = n.path(field);
		return v.isString() && !v.asString().isBlank() ? v.asString().trim() : null;
	}

}
