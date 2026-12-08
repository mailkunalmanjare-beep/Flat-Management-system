package com.flatapp.payment;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;

import org.junit.jupiter.api.Test;

import tools.jackson.databind.json.JsonMapper;

/** ADR-038: the OpenAI answer is parsed defensively; the owner's warnings compare it with what was sent. */
class ScreenshotReaderTests {

	static final JsonMapper JSON = JsonMapper.builder().build();

	static String answer(String content) {
		var root = JSON.createObjectNode();
		root.putArray("choices").addObject().putObject("message").put("content", content);
		return root.toString();
	}

	static ScreenshotReader reader(String response) {
		return new ScreenshotReader(JSON, "sk-test", "gpt-4o-mini", body -> response);
	}

	static final byte[] IMG = { 1, 2, 3 };

	@Test
	void readsASuccessfulPayment() {
		var r = reader(answer("{\"status\":\"SUCCESS\",\"utr\":\"4123 5678 9012\",\"amount\":3870.97,\"paidAt\":\"2026-12-08T10:15\","
				+ "\"payeeUpi\":\"owner@okaxis\",\"payeeName\":\"Owner\",\"app\":\"Google Pay\"}")).read(IMG, "image/png");
		assertThat(r.ok()).isTrue();
		assertThat(r.utr()).isEqualTo("412356789012");
		assertThat(r.amount()).isEqualByComparingTo("3870.97");
		assertThat(r.payeeUpi()).isEqualTo("owner@okaxis");
	}

	@Test
	void noKeyBadAnswerOrNoPaymentFail() {
		assertThat(new ScreenshotReader(JSON, "", "m", body -> { throw new AssertionError("no call without a key"); }).read(IMG, "image/png").ok())
			.isFalse();
		assertThat(reader("not json").read(IMG, "image/png").ok()).isFalse();
		assertThat(reader(null).read(IMG, "image/png").ok()).isFalse();
		var cat = reader(answer("{\"status\":\"UNKNOWN\",\"utr\":null,\"amount\":null,\"paidAt\":null,\"payeeUpi\":null,\"payeeName\":null,\"app\":null}"))
			.read(IMG, "image/png");
		assertThat(cat.ok()).isFalse();
		var shortUtr = reader(answer("{\"status\":\"SUCCESS\",\"utr\":\"T2312\",\"amount\":500,\"paidAt\":null,\"payeeUpi\":null,\"payeeName\":null,\"app\":null}"))
			.read(IMG, "image/png");
		assertThat(shortUtr.utr()).isNull();
		assertThat(shortUtr.ok()).isTrue();
	}

	@Test
	void requestSendsTheImageAndAStrictSchema() {
		String body = reader("").request(IMG, "image/png");
		assertThat(body).contains("data:image/png;base64,AQID").contains("\"strict\":true").contains("gpt-4o-mini");
	}

	@Test
	void flagsForTheOwner() {
		var today = LocalDate.of(2026, 12, 8);
		var good = new ScreenshotReader.Read(true, "SUCCESS", "123456789012", new BigDecimal("500"), "2026-12-08T10:00", "Owner@OKAXIS", null, null);
		assertThat(PaymentProofService.flags(good, "123456789012", new BigDecimal("500.00"), "owner@okaxis", today)).isEmpty();
		assertThat(PaymentProofService.flags(ScreenshotReader.Read.failed(), "123456789012", BigDecimal.TEN, null, today))
			.containsExactly("READ_FAILED");
		var bad = new ScreenshotReader.Read(true, "PENDING", "999999999999", new BigDecimal("400"), "2026-11-20", "someone@ybl", null, null);
		assertThat(PaymentProofService.flags(bad, "123456789012", new BigDecimal("500"), "owner@okaxis", today))
			.containsExactly("NOT_SUCCESS", "UTR_CHANGED", "AMOUNT_CHANGED", "PAYEE_MISMATCH", "DATE_OLD");
	}

}
