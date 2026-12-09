package com.flatapp.police;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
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

/** ADR-043: the form is validated; only the operator approves or rejects. */
@WebMvcTest(PoliceVerificationController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class PoliceVerificationControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	PoliceVerificationService service;

	static final UUID ME = UUID.randomUUID(), ID = UUID.randomUUID(), FLAT = UUID.randomUUID();

	static RequestPostProcessor as(String role) {
		return jwt().jwt(j -> j.subject(ME.toString()).claim("app_role", role).claim("org_id", UUID.randomUUID().toString()));
	}

	static final String ADDRESS = """
			{"city":"Pune","state":"Maharashtra","district":"Pune","policeStation":"Hinjewadi","pincode":"411057"}""";

	static String form(String pincode) {
		return """
				{"flatId":"%s","photoKey":"police/x/p.jpg","idDocKey":"police/x/i.pdf","details":{
				 "personal":{"firstName":"Asha","relativeName":"Ramesh Patil","relationType":"D_O","mobile":"+919876543210",
				   "purpose":"RESIDENTIAL","occupation":"Service","gender":"F","dateOfBirth":"1995-04-01"},
				 "present":%s,"permanent":%s,
				 "family":[{"firstName":"Ravi","relationship":"Brother","dateOfBirth":"2001-02-03"}],
				 "idType":"AADHAAR","idLast4":"1234"}}""".formatted(FLAT, ADDRESS.replace("411057", pincode), ADDRESS);
	}

	@Test
	void residentSubmitsAValidForm() throws Exception {
		org.mockito.BDDMockito.given(service.submit(any(), eq(FLAT), any(), any(), any())).willReturn(ID);
		mvc.perform(post("/api/v1/resident/police-verification").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON)
				.content(form("411057")))
			.andExpect(status().isCreated());
		verify(service).submit(any(), eq(FLAT), any(), eq("police/x/p.jpg"), eq("police/x/i.pdf"));
	}

	@Test
	void badPincodeIsRefused() throws Exception {
		mvc.perform(post("/api/v1/resident/police-verification").with(as("RESIDENT")).contentType(MediaType.APPLICATION_JSON)
				.content(form("12")))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.field").value("details.present.pincode"));
		verifyNoInteractions(service);
	}

	@Test
	void ownersCannotDecide() throws Exception {
		mvc.perform(post("/api/v1/ops/police-verifications/" + ID + "/approve").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"certificateKey\":\"police/x/c.pdf\"}"))
			.andExpect(status().isForbidden());
		mvc.perform(post("/api/v1/ops/police-verifications/" + ID + "/reject").with(as("OWNER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"Blurry photo\"}"))
			.andExpect(status().isForbidden());
		verifyNoInteractions(service);
	}

	@Test
	void operatorRejectsWithAReason() throws Exception {
		mvc.perform(post("/api/v1/ops/police-verifications/" + ID + "/reject").with(as("SUPER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\" \"}"))
			.andExpect(status().isBadRequest());
		mvc.perform(post("/api/v1/ops/police-verifications/" + ID + "/reject").with(as("SUPER_ADMIN"))
				.contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"Blurry photo \"}"))
			.andExpect(status().isNoContent());
		verify(service).reject(ME, ID, "Blurry photo");
	}

}
