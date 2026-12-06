package com.flatapp.notification;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.concurrent.atomic.AtomicReference;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import com.sun.net.httpserver.HttpServer;

import tools.jackson.databind.json.JsonMapper;

/** ADR-031: the gateway call against a fake gateway on loopback (no real SMS). */
class SmsGatewayTests {

	final JsonMapper json = JsonMapper.builder().build();
	HttpServer server;
	final AtomicReference<String> auth = new AtomicReference<>(), body = new AtomicReference<>();

	@AfterEach
	void stop() {
		if (server != null) {
			server.stop(0);
		}
	}

	private String fake(int status, String reply, long delayMs) throws IOException {
		server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
		server.createContext("/message", ex -> {
			auth.set(ex.getRequestHeaders().getFirst("Authorization"));
			body.set(new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
			try {
				Thread.sleep(delayMs);
			}
			catch (InterruptedException e) {
				Thread.currentThread().interrupt();
			}
			byte[] b = reply.getBytes(StandardCharsets.UTF_8);
			ex.sendResponseHeaders(status, b.length);
			ex.getResponseBody().write(b);
			ex.close();
		});
		server.start();
		return "http://127.0.0.1:" + server.getAddress().getPort() + "/message";
	}

	private SmsGateway gateway(String url, int timeoutSeconds) {
		return new SmsGateway(json, url, "user", "pass", timeoutSeconds * 1000L);
	}

	@Test
	void sendsBasicAuthAndTheDocumentedJson() throws Exception {
		var g = gateway(fake(202, "{\"id\":\"msg-1\",\"state\":\"Pending\"}", 0), 5);
		var r = g.send("+91 98765-43210", "Your FlatDesk verification code is 123456.");
		assertThat(r.id()).isEqualTo("msg-1");
		assertThat(r.state()).as("accepted, not delivered").isEqualTo("Pending");
		assertThat(auth.get()).isEqualTo("Basic " + Base64.getEncoder().encodeToString("user:pass".getBytes(StandardCharsets.UTF_8)));
		var sent = json.readTree(body.get());
		assertThat(sent.path("phoneNumbers").get(0).asString()).isEqualTo("+919876543210");
		assertThat(sent.path("textMessage").path("text").asString()).isEqualTo("Your FlatDesk verification code is 123456.");
	}

	@Test
	void wrongCredentialsFailWithoutRetryOrSecrets() throws Exception {
		var g = gateway(fake(401, "{\"message\":\"Unauthorized\"}", 0), 5);
		assertThatThrownBy(() -> g.send("+919876543210", "code 123456"))
			.isInstanceOfSatisfying(SmsGateway.SendFailed.class, e -> {
				assertThat(e.retryable()).isFalse();
				assertThat(e.getMessage()).doesNotContain("pass", "123456");
			});
	}

	@Test
	void serverErrorIsRetryableAndHidesTheBody() throws Exception {
		var g = gateway(fake(500, "echo: code 123456", 0), 5);
		assertThatThrownBy(() -> g.send("+919876543210", "code 123456"))
			.isInstanceOfSatisfying(SmsGateway.SendFailed.class, e -> {
				assertThat(e.retryable()).isTrue();
				assertThat(e.getMessage()).doesNotContain("123456");
			});
	}

	@Test
	void timeoutIsAFailureNotSuccess() throws Exception {
		var g = gateway(fake(202, "{}", 2500), 1);
		assertThatThrownBy(() -> g.send("+919876543210", "x"))
			.isInstanceOfSatisfying(SmsGateway.SendFailed.class, e -> assertThat(e.getMessage()).contains("timed out"));
	}

	@Test
	void missingOrUnsafeConfigFailsClearly() {
		assertThatThrownBy(() -> new SmsGateway(json, "", "u", "p", 5000).send("+919876543210", "x"))
			.isInstanceOf(SmsGateway.NotConfigured.class).hasMessageContaining("SMS_GATEWAY_URL");
		assertThatThrownBy(() -> new SmsGateway(json, "https://api.sms-gate.app/3rdparty/v1/message", "u", "", 5000).send("+919876543210", "x"))
			.isInstanceOf(SmsGateway.NotConfigured.class).hasMessageContaining("SMS_GATEWAY_PASSWORD");
		assertThat(new SmsGateway(json, "http://gateway.example.com/message", "u", "p", 5000).configured())
			.as("credentials never over plain HTTP to a remote host").isFalse();
	}

	@Test
	void phoneNumbersAreNormalisedToE164() {
		assertThat(SmsGateway.e164("919876543210")).isEqualTo("+919876543210");
		assertThat(SmsGateway.e164("+1 (415) 555-0100")).isEqualTo("+14155550100");
		assertThat(SmsGateway.e164("98765")).isNull();
		assertThat(SmsGateway.e164("+0123456789")).isNull();
		assertThat(SmsGateway.e164("abc")).isNull();
		assertThat(SmsGateway.e164(null)).isNull();
	}

}
