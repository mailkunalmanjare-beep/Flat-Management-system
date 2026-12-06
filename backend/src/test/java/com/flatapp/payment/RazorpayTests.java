package com.flatapp.payment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.billing.BillingService;
import com.flatapp.common.ApiException;
import com.flatapp.platform.OrgSettings;
import com.flatapp.platform.OrganizationService;

import tools.jackson.databind.json.JsonMapper;

class RazorpayTests {

	static final UUID ORG = UUID.randomUUID();
	final Razorpay.Keys keys = new Razorpay.Keys("rzp_test_x", "key_secret", "hook_secret");

	@Test
	void webhookSignatureIsHmacSha256OfRawBody() {
		String body = "{\"event\":\"payment_link.paid\"}";
		String good = Razorpay.hmac("hook_secret", body);
		assertThat(Razorpay.validWebhook(keys, body, good)).isTrue();
		assertThat(Razorpay.validWebhook(keys, body + " ", good)).isFalse();
		assertThat(Razorpay.validWebhook(keys, body, null)).isFalse();
		assertThat(Razorpay.validWebhook(new Razorpay.Keys("k", "s", ""), body, good)).as("no secret, no trust").isFalse();
	}

	@Test
	void webhookWithBadSignatureIsRejectedAndRecordsNothing() {
		RazorpayAccounts accounts = mock(RazorpayAccounts.class);
		PaymentService payments = mock(PaymentService.class);
		given(accounts.find(ORG)).willReturn(Optional.of(keys));
		var service = service(accounts, payments, null);
		String body = "{\"event\":\"payment.captured\",\"payload\":{\"payment\":{\"entity\":{\"id\":\"pay_1\",\"status\":\"captured\",\"amount\":100,"
				+ "\"notes\":{\"org_id\":\"" + ORG + "\",\"invoice_id\":\"" + UUID.randomUUID() + "\"}}}}}";

		assertThatThrownBy(() -> service.webhook(ORG, body, Razorpay.hmac("wrong_secret", body)))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("BAD_SIGNATURE"));
		assertThatThrownBy(() -> service.webhook(UUID.randomUUID(), body, Razorpay.hmac("hook_secret", body)))
			.as("an org without its own Razorpay cannot be paid by webhook").isInstanceOf(ApiException.class);
		verifyNoInteractions(payments);
	}

	@Test
	void checkoutSignatureUsesOrderAndPayment() {
		assertThat(Razorpay.validCheckout(keys, "order_1", "pay_1", Razorpay.hmac("key_secret", "order_1|pay_1"))).isTrue();
		assertThat(Razorpay.validCheckout(keys, "order_1", "pay_2", Razorpay.hmac("key_secret", "order_1|pay_1"))).isFalse();
	}

	@Test
	void paise() {
		assertThat(Razorpay.paise(new BigDecimal("12500.50"))).isEqualTo(1250050L);
	}

	@Test
	void paymentGoesToTheOldestBillFirst() {
		var oct = bill("2026-10-05", "15400.00", "8200.00"); // 7,200 left
		var nov = bill("2026-11-05", "15400.00", "0.00");
		var alloc = PaymentService.allocate(List.of(oct, nov), new BigDecimal("10000.00"));
		assertThat(alloc).extracting(PaymentService.Allocation::id).containsExactly(oct.id(), nov.id());
		assertThat(alloc.get(0).take()).isEqualByComparingTo("7200.00");
		assertThat(alloc.get(1).take()).as("rest stays PARTIAL with 12,600 left").isEqualByComparingTo("2800.00");
		assertThat(PaymentService.allocate(List.of(oct, nov), new BigDecimal("500.00"))).hasSize(1);
	}

	@Test
	void partPaymentNeedsPermissionAndAtLeast500() {
		OrganizationService orgs = mock(OrganizationService.class);
		given(orgs.settings(ORG)).willReturn(settings(true));
		var service = service(mock(RazorpayAccounts.class), mock(PaymentService.class), orgs);
		BigDecimal due = new BigDecimal("14400.00");

		assertThat(service.amountToPay(ORG, due, null)).as("no amount = full balance").isEqualByComparingTo("14400.00");
		assertThat(service.amountToPay(ORG, due, new BigDecimal("500"))).isEqualByComparingTo("500.00");
		assertThat(service.amountToPay(ORG, new BigDecimal("300.00"), new BigDecimal("300"))).as("a small full balance is fine")
			.isEqualByComparingTo("300.00");
		assertThatThrownBy(() -> service.amountToPay(ORG, due, new BigDecimal("499.99")))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("AMOUNT_TOO_SMALL"));
		assertThatThrownBy(() -> service.amountToPay(ORG, due, new BigDecimal("14400.01")))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("AMOUNT_EXCEEDS_DUE"));

		given(orgs.settings(ORG)).willReturn(settings(false));
		assertThatThrownBy(() -> service.amountToPay(ORG, due, new BigDecimal("1000")))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("PARTIAL_NOT_ALLOWED"));
	}

	private static OnlinePaymentService service(RazorpayAccounts accounts, PaymentService payments, OrganizationService orgs) {
		return new OnlinePaymentService(new Razorpay(JsonMapper.builder().build()), accounts, mock(LinkRepository.class), payments,
				mock(BillingService.class), null, null, orgs, null, JsonMapper.builder().build());
	}

	private static OrgSettings.Settings settings(boolean partial) {
		return new OrgSettings.Settings(ORG, 5, 5, 3, "NONE", BigDecimal.ZERO, List.of(), true, partial, "INV", "RCP", null, Map.of(), null);
	}

	private static BillingService.InvoiceInfo bill(String due, String total, String paid) {
		return new BillingService.InvoiceInfo(UUID.randomUUID(), null, null, null, "INV", "MONTHLY", due.substring(0, 7), null,
				LocalDate.parse(due), new BigDecimal(total), new BigDecimal(paid), "UNPAID");
	}

}
