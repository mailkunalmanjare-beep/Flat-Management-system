package com.flatapp.payment;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;

import org.junit.jupiter.api.Test;

import tools.jackson.databind.json.JsonMapper;

class RazorpayTests {

	final Razorpay rp = new Razorpay(JsonMapper.builder().build(), "rzp_test_x", "key_secret", "hook_secret");

	@Test
	void webhookSignatureIsHmacSha256OfRawBody() {
		String body = "{\"event\":\"payment_link.paid\"}";
		String good = Razorpay.hmac("hook_secret", body);
		assertThat(rp.validWebhook(body, good)).isTrue();
		assertThat(rp.validWebhook(body + " ", good)).isFalse();
		assertThat(rp.validWebhook(body, null)).isFalse();
		assertThat(new Razorpay(JsonMapper.builder().build(), "k", "s", "").validWebhook(body, good)).as("no secret, no trust").isFalse();
	}

	@Test
	void checkoutSignatureUsesOrderAndPayment() {
		assertThat(rp.validCheckout("order_1", "pay_1", Razorpay.hmac("key_secret", "order_1|pay_1"))).isTrue();
		assertThat(rp.validCheckout("order_1", "pay_2", Razorpay.hmac("key_secret", "order_1|pay_1"))).isFalse();
	}

	@Test
	void paise() {
		assertThat(Razorpay.paise(new BigDecimal("12500.50"))).isEqualTo(1250050L);
	}

}
