package com.flatapp.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.junit.jupiter.api.Test;

import com.flatapp.notification.SmsGateway;

import tools.jackson.databind.json.JsonMapper;

/** Supabase "Send SMS" hook → SMS gateway (mocked). Supabase itself checks the code (wrong / expired / reused). */
class SmsHookTests {

	static final byte[] KEY = "test-hook-key-32-bytes-long-1234".getBytes(StandardCharsets.UTF_8);
	static final String SECRET = "v1,whsec_" + Base64.getEncoder().encodeToString(KEY);
	static final Instant NOW = Instant.parse("2026-12-06T10:00:00Z");

	final SmsGateway gateway = mock(SmsGateway.class);
	Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);

	private SmsHook hook(String secret) {
		return new SmsHook(gateway, JsonMapper.builder().build(), secret, "FlatDesk", new Clock() {
			public java.time.ZoneId getZone() { return ZoneOffset.UTC; }
			public Clock withZone(java.time.ZoneId z) { return this; }
			public Instant instant() { return clock.instant(); }
		}, Duration.ofSeconds(60), 5);
	}

	static String body(String phone, String otp) {
		return "{\"user\":{\"id\":\"u1\",\"phone\":\"" + phone + "\"},\"sms\":{\"otp\":\"" + otp + "\"}}";
	}

	static String sign(String id, long ts, String body) throws Exception {
		Mac mac = Mac.getInstance("HmacSHA256");
		mac.init(new SecretKeySpec(KEY, "HmacSHA256"));
		return "v1," + Base64.getEncoder().encodeToString(mac.doFinal((id + "." + ts + "." + body).getBytes(StandardCharsets.UTF_8)));
	}

	SmsHook.Result call(SmsHook h, String body) throws Exception {
		long ts = clock.instant().getEpochSecond();
		return h.handle("msg_1", String.valueOf(ts), sign("msg_1", ts, body), body);
	}

	@Test
	void signedRequestSendsTheCodeToTheE164Number() throws Exception {
		var r = call(hook(SECRET), body("919876543210", "123456"));
		assertThat(r.ok()).isTrue();
		assertThat(r.message()).isNull();
		verify(gateway).send(eq("+919876543210"), contains("123456"));
	}

	@Test
	void badSignatureOrStaleTimestampSendsNothing() throws Exception {
		var h = hook(SECRET);
		String b = body("919876543210", "123456");
		long ts = NOW.getEpochSecond();
		assertThat(h.handle("msg_1", String.valueOf(ts), "v1,AAAA", b).status()).isEqualTo(401);
		assertThat(h.handle("msg_1", String.valueOf(ts), sign("msg_1", ts, b), b.replace("123456", "654321")).status())
			.as("body changed after signing").isEqualTo(401);
		long old = NOW.minus(Duration.ofMinutes(6)).getEpochSecond();
		assertThat(h.handle("msg_1", String.valueOf(old), sign("msg_1", old, b), b).status()).as("replay").isEqualTo(401);
		assertThat(h.handle(null, null, null, b).status()).isEqualTo(401);
		verify(gateway, never()).send(anyString(), anyString());
	}

	@Test
	void missingSecretRefusesClearly() throws Exception {
		assertThat(call(hook(""), body("919876543210", "123456")).status()).isEqualTo(503);
		verify(gateway, never()).send(anyString(), anyString());
	}

	@Test
	void invalidPhoneIsRejected() throws Exception {
		assertThat(call(hook(SECRET), body("12345", "123456")).status()).isEqualTo(400);
		verify(gateway, never()).send(anyString(), anyString());
	}

	@Test
	void cooldownAndHourlyLimitPerPhone() throws Exception {
		var h = hook(SECRET);
		String b = body("919876543210", "123456");
		assertThat(call(h, b).ok()).isTrue();
		assertThat(call(h, b).status()).as("resend within 60 s").isEqualTo(429);
		assertThat(call(h, body("919812345678", "111111")).ok()).as("other numbers are not affected").isTrue();
		for (int i = 1; i < 5; i++) {
			clock = Clock.fixed(clock.instant().plusSeconds(61), ZoneOffset.UTC);
			assertThat(call(h, b).ok()).isTrue();
		}
		clock = Clock.fixed(clock.instant().plusSeconds(61), ZoneOffset.UTC);
		assertThat(call(h, b).status()).as("6th code within the hour").isEqualTo(429);
		clock = Clock.fixed(clock.instant().plus(Duration.ofMinutes(61)), ZoneOffset.UTC);
		assertThat(call(h, b).ok()).as("window moves on").isTrue();
	}

	@Test
	void gatewayFailureIsNotSuccessAndLeaksNothing() throws Exception {
		given(gateway.send(anyString(), anyString())).willThrow(mock(SmsGateway.SendFailed.class));
		var r = call(hook(SECRET), body("919876543210", "123456"));
		assertThat(r.ok()).isFalse();
		assertThat(r.status()).isEqualTo(502);
		assertThat(r.message()).doesNotContain("123456");
	}

	@Test
	void logsMaskThePhone() {
		assertThat(SmsHook.mask("+919876543210")).isEqualTo("+9198******10");
	}

}
