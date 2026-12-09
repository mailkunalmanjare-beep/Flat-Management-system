package com.flatapp.ops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** ADR-041: every operator endpoint needs SUPER_ADMIN and an authenticator code; changes need a reason. */
@WebMvcTest(OpsController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class OpsControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	OpsService ops;

	static final UUID ME = UUID.randomUUID(), ID = UUID.randomUUID();

	static RequestPostProcessor as(String role, String aal) {
		return jwt().jwt(j -> j.subject(ME.toString()).claim("app_role", role).claim("aal", aal).claim("org_id", UUID.randomUUID().toString()));
	}

	static final String REASON = "{\"reason\":\"Asked by the owner\"}";

	List<MockHttpServletRequestBuilder> all() {
		return List.of(get("/api/v1/ops/dashboard"), get("/api/v1/ops/organizations"), get("/api/v1/ops/organizations/" + ID),
				get("/api/v1/ops/organizations/" + ID + "/activity"), get("/api/v1/ops/users?q=98765"),
				get("/api/v1/ops/announcements"),
				put("/api/v1/ops/organizations/" + ID + "/status").contentType(MediaType.APPLICATION_JSON)
					.content("{\"status\":\"SUSPENDED\",\"reason\":\"Unpaid\"}"),
				post("/api/v1/ops/users/" + ID + "/disable").contentType(MediaType.APPLICATION_JSON).content(REASON),
				post("/api/v1/ops/users/" + ID + "/enable").contentType(MediaType.APPLICATION_JSON).content(REASON),
				post("/api/v1/ops/users/" + ID + "/remove").contentType(MediaType.APPLICATION_JSON).content(REASON));
	}

	@Test
	void ownersAreRefused() throws Exception {
		for (var r : all()) {
			mvc.perform(r.with(as("OWNER_ADMIN", "aal2"))).andExpect(status().isForbidden());
		}
		verifyNoInteractions(ops);
	}

	@Test
	void operatorNeedsNoAuthenticatorCode() throws Exception {
		mvc.perform(get("/api/v1/ops/dashboard").with(as("SUPER_ADMIN", "aal1"))).andExpect(status().isOk());
	}

	@Test
	void operatorDisablesWithAReason() throws Exception {
		mvc.perform(post("/api/v1/ops/users/" + ID + "/disable").with(as("SUPER_ADMIN", "aal2"))
				.contentType(MediaType.APPLICATION_JSON).content(REASON))
			.andExpect(status().isNoContent());
		verify(ops).setUserActive(eq(ME), eq(ID), eq(false), eq("Asked by the owner"));
	}

	@Test
	void changesWithoutAReasonAreRefused() throws Exception {
		mvc.perform(post("/api/v1/ops/users/" + ID + "/remove").with(as("SUPER_ADMIN", "aal2"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\" \"}"))
			.andExpect(status().isBadRequest());
		mvc.perform(put("/api/v1/ops/organizations/" + ID + "/status").with(as("SUPER_ADMIN", "aal2"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"SUSPENDED\"}"))
			.andExpect(status().isBadRequest());
		verifyNoInteractions(ops);
	}

	@Test
	void operatorInvitesAnOwnerByMobile() throws Exception {
		mvc.perform(post("/api/v1/ops/owner-invites").with(as("SUPER_ADMIN", "aal1")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"name\":\"Asha\",\"phone\":\"+919876543210\",\"planCode\":\"PRO\"}"))
			.andExpect(status().isCreated());
		verify(ops).inviteOwner(eq(ME), eq("Asha"), any(), eq("+919876543210"), eq("PRO"), any());
		mvc.perform(post("/api/v1/ops/owner-invites").with(as("OWNER_ADMIN", "aal2")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"name\":\"Asha\",\"phone\":\"+919876543210\",\"planCode\":\"PRO\"}"))
			.andExpect(status().isForbidden());
	}

	@Test
	void ownersDismissAnnouncements() throws Exception {
		mvc.perform(post("/api/v1/announcements/" + ID + "/dismiss").with(as("OWNER_ADMIN", "aal1"))).andExpect(status().isNoContent());
		verify(ops).dismiss(any(), eq(ID));
	}

}
