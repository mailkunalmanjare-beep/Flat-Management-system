package com.flatapp.agreement;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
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

import tools.jackson.databind.json.JsonMapper;

/** ADR-044: forms are validated; residents can't act as the owner; only the operator registers or rejects. */
@WebMvcTest(RentAgreementController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class RentAgreementControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	RentAgreementService service;

	static final UUID ME = UUID.randomUUID(), ID = UUID.randomUUID(), FLAT = UUID.randomUUID();

	static RequestPostProcessor as(String role) {
		return jwt().jwt(j -> j.subject(ME.toString()).claim("app_role", role).claim("org_id", UUID.randomUUID().toString()));
	}

	static final String TERMS = """
			{"startDate":"2026-12-01","endDate":"2027-10-31","months":11,"rent":15000,"deposit":50000,"purpose":"RESIDENTIAL",
			 "lockInMonths":6,"noticeMonths":1,"maintenance":"INCLUDED"}""";

	static String person(String aadhaarLast4) {
		return """
				{"name":"Asha Patil","mobile":"+919876543210","email":"asha@example.test","dateOfBirth":"1990-04-01",
				 "address":"12 MG Road, Pune","aadhaarLast4":"%s","panLast4":"123F",
				 "aadhaarKey":"agreements/o/a.pdf","panKey":"agreements/o/p.pdf","photoKey":"agreements/o/f.jpg"}""".formatted(aadhaarLast4);
	}

	static final String WITNESS = """
			{"name":"Ravi","address":"Pune","mobile":"+919800000000","aadhaarLast4":"9876","aadhaarKey":"agreements/o/w.pdf"}""";

	@Test
	void ownerSendsTerms() throws Exception {
		org.mockito.BDDMockito.given(service.create(any(), eq(FLAT), any(), any())).willReturn(ID);
		mvc.perform(post("/api/v1/rent-agreements").with(as("OWNER_ADMIN")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"flatId\":\"%s\",\"terms\":%s}".formatted(FLAT, TERMS)))
			.andExpect(status().isCreated());
		verify(service).create(any(), eq(FLAT), any(), eq(null));
	}

	@Test
	void badOwnerDetailsAreRefusedWithTheField() throws Exception {
		mvc.perform(put("/api/v1/rent-agreements/profile").with(as("OWNER_ADMIN")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"owner\":%s,\"witness\":%s}".formatted(person("12345678"), WITNESS)))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.field").value("owner.aadhaarLast4"));
		verifyNoInteractions(service);
	}

	@Test
	void residentsCannotActAsTheOwner() throws Exception {
		mvc.perform(post("/api/v1/rent-agreements").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON)
				.content("{\"flatId\":\"%s\",\"terms\":%s}".formatted(FLAT, TERMS)))
			.andExpect(status().isForbidden());
		verifyNoInteractions(service);
	}

	@Test
	void ownersCannotRegisterOrReject() throws Exception {
		mvc.perform(post("/api/v1/ops/rent-agreements/" + ID + "/register").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"agreementKey\":\"agreements/o/r.pdf\"}"))
			.andExpect(status().isForbidden());
		mvc.perform(post("/api/v1/ops/rent-agreements/" + ID + "/reject").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"Blurry\",\"fixBy\":\"TENANT\"}"))
			.andExpect(status().isForbidden());
		verifyNoInteractions(service);
	}

	@Test
	void rejectNeedsAReasonAndWhoFixesIt() throws Exception {
		mvc.perform(post("/api/v1/ops/rent-agreements/" + ID + "/reject").with(as("SUPER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"Blurry PAN\"}"))
			.andExpect(status().isBadRequest());
		mvc.perform(post("/api/v1/ops/rent-agreements/" + ID + "/reject").with(as("SUPER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\" Blurry PAN \",\"fixBy\":\"TENANT\"}"))
			.andExpect(status().isNoContent());
		verify(service).reject(ME, ID, "Blurry PAN", "TENANT");
	}

	@Test
	void theTenantNeverGetsTheOwnersFileKeys() {
		var json = JsonMapper.builder().build();
		var owner = json.readTree("{\"terms\":" + TERMS + ",\"owner\":" + person("1234") + ",\"witness\":" + WITNESS
				+ ",\"property\":{\"proofType\":\"INDEX_II\",\"ownershipKey\":\"agreements/o/i.pdf\",\"electricityKey\":\"agreements/o/e.pdf\"}}");
		var a = new RentAgreementService.Agreement(ID, FLAT, null, null, "WAITING_TENANT", owner, null, null, null, null, null, null, null);

		var shown = RentAgreementService.withoutOwnerFiles(a).ownerPart();
		var keys = new ArrayList<String>();
		RentAgreementService.collectKeys(shown, keys);
		assertThat(keys).isEmpty();
		assertThat(shown.path("owner").path("name").asString()).isEqualTo("Asha Patil");
		assertThat(shown.has("property")).isFalse();
		// the stored copy is untouched (the operator and the owner still see everything)
		var all = new ArrayList<String>();
		RentAgreementService.collectKeys(a.ownerPart(), all);
		assertThat(all).hasSize(6);
	}

}
