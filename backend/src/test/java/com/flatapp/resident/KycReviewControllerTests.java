package com.flatapp.resident;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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

/** ADR-036: only an admin decides a tenant's KYC, with one call. */
@WebMvcTest(ResidentAdminController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class KycReviewControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	InviteService invites;

	@MockitoBean
	ResidentService residents;

	static final UUID OCC = UUID.randomUUID();

	static RequestPostProcessor as(String role) {
		return jwt().jwt(j -> j.subject(UUID.randomUUID().toString()).claim("app_role", role).claim("org_id", UUID.randomUUID().toString()));
	}

	@Test
	void adminApproves() throws Exception {
		mvc.perform(post("/api/v1/occupants/" + OCC + "/kyc/review").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"approve\":true}"))
			.andExpect(status().isNoContent());
		verify(residents).reviewKyc(any(), eq(OCC), eq(true), eq(null));
	}

	@Test
	void residentsAndStrangersCannotDecide() throws Exception {
		mvc.perform(post("/api/v1/occupants/" + OCC + "/kyc/review").contentType(MediaType.APPLICATION_JSON).content("{\"approve\":true}"))
			.andExpect(status().isUnauthorized());
		mvc.perform(post("/api/v1/occupants/" + OCC + "/kyc/review").with(as("RESIDENT"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"approve\":true}"))
			.andExpect(status().isForbidden());
		verifyNoInteractions(residents);
	}

	@Test
	void aReasonLongerThan300IsRefused() throws Exception {
		mvc.perform(post("/api/v1/occupants/" + OCC + "/kyc/review").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"approve\":false,\"reason\":\"" + "x".repeat(301) + "\"}"))
			.andExpect(status().isBadRequest());
		verifyNoInteractions(residents);
	}

}
