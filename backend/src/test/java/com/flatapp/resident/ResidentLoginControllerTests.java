package com.flatapp.resident;

import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

/** ADR-033: sign-in needs no token, checks the shapes, and gives every wrong answer the same reply. */
@WebMvcTest(ResidentController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class ResidentLoginControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	InviteService invites;

	@MockitoBean
	ResidentService residents;

	@Test
	void signInIsPublicAndReturnsTheSession() throws Exception {
		given(invites.login("Rahul Sharma", "+919876543210")).willReturn(new ResidentLogin.Session("access", "refresh"));
		mvc.perform(post("/api/v1/resident/login").contentType(MediaType.APPLICATION_JSON)
				.content("{\"name\":\"Rahul Sharma\",\"phone\":\"+919876543210\"}"))
			.andExpect(status().isOk())
			.andExpect(jsonPath("$.refreshToken").value("refresh"));
	}

	@Test
	void badShapesAreRefusedBeforeAnyLookup() throws Exception {
		for (String body : new String[] { "{\"name\":\"Rahul\"}",
				"{\"name\":\"Rahul\",\"phone\":\"98765\"}", "{\"name\":\"\",\"phone\":\"+919876543210\"}" }) {
			mvc.perform(post("/api/v1/resident/login").contentType(MediaType.APPLICATION_JSON).content(body))
				.andExpect(status().isBadRequest());
		}
		verifyNoInteractions(invites);
	}

	@Test
	void aWrongAnswerSaysNothingAboutWhichPart() throws Exception {
		given(invites.login("Rahul Sharma", "+919876543210")).willThrow(InviteService.WRONG);
		mvc.perform(post("/api/v1/resident/login").contentType(MediaType.APPLICATION_JSON)
				.content("{\"name\":\"Rahul Sharma\",\"phone\":\"+919876543210\"}"))
			.andExpect(status().isUnauthorized())
			.andExpect(jsonPath("$.code").value("WRONG_LOGIN"));
	}

}
