package com.flatapp.payment;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

import com.flatapp.common.ApiException;

/** ADR-037: residents send UPI screenshots, only admins approve or reject them. */
@WebMvcTest(PaymentProofController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class PaymentProofControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	PaymentProofService proofs;

	static final UUID ID = UUID.randomUUID();

	static final String GOOD = "{\"invoiceId\":\"" + ID + "\",\"amount\":3870.97,\"utr\":\"123456789012\",\"fileKey\":\"proofs/o/x.png\"}";

	static RequestPostProcessor as(String role) {
		return jwt().jwt(j -> j.subject(UUID.randomUUID().toString()).claim("app_role", role).claim("org_id", UUID.randomUUID().toString()));
	}

	@Test
	void residentSendsAProof() throws Exception {
		mvc.perform(post("/api/v1/resident/payment-proofs").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON).content(GOOD))
			.andExpect(status().isCreated());
		verify(proofs).submit(any(), eq(ID), eq(null), eq(new BigDecimal("3870.97")), eq("123456789012"), eq("proofs/o/x.png"));
	}

	@Test
	void aUtrMustBe12Digits() throws Exception {
		mvc.perform(post("/api/v1/resident/payment-proofs").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON)
				.content(GOOD.replace("123456789012", "T2312ABC")))
			.andExpect(status().isBadRequest());
		verifyNoInteractions(proofs);
	}

	@Test
	void onlyAdminsDecide() throws Exception {
		mvc.perform(post("/api/v1/payment-proofs/" + ID + "/approve")).andExpect(status().isUnauthorized());
		mvc.perform(post("/api/v1/payment-proofs/" + ID + "/approve").with(as("RESIDENT"))).andExpect(status().isForbidden());
		mvc.perform(post("/api/v1/payment-proofs/" + ID + "/reject").with(as("OWNER_ADMIN")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"reason\":\"\"}"))
			.andExpect(status().isBadRequest());
		verifyNoInteractions(proofs);
		mvc.perform(post("/api/v1/payment-proofs/" + ID + "/approve").with(as("OWNER_ADMIN"))).andExpect(status().isOk());
		verify(proofs).approve(any(), eq(ID));
	}

	@Test
	void onlyResidentsReadScreenshots() throws Exception {
		mvc.perform(post("/api/v1/resident/payment-proofs/read").contentType(MediaType.APPLICATION_JSON).content("{\"fileKey\":\"proofs/o/x.png\"}"))
			.andExpect(status().isUnauthorized());
		mvc.perform(post("/api/v1/resident/payment-proofs/read").with(as("OWNER_ADMIN")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"fileKey\":\"proofs/o/x.png\"}"))
			.andExpect(status().isForbidden());
		mvc.perform(post("/api/v1/resident/payment-proofs/read").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"fileKey\":\"proofs/o/x.png\"}"))
			.andExpect(status().isOk());
		verify(proofs).readScreenshot(any(), eq("proofs/o/x.png"));
	}

	@Test
	void amountRules() {
		var due = new BigDecimal("3870.97");
		assertThatCode(() -> PaymentProofService.checkAmount(due, due, false)).doesNotThrowAnyException();
		assertThatCode(() -> PaymentProofService.checkAmount(new BigDecimal("1000"), due, true)).doesNotThrowAnyException();
		assertThatThrownBy(() -> PaymentProofService.checkAmount(new BigDecimal("1000"), due, false)).isInstanceOf(ApiException.class)
			.hasMessageContaining("full");
		assertThatThrownBy(() -> PaymentProofService.checkAmount(new BigDecimal("3871"), due, true)).isInstanceOf(ApiException.class);
		assertThatThrownBy(() -> PaymentProofService.checkAmount(due, BigDecimal.ZERO, true)).isInstanceOf(ApiException.class);
	}

}
