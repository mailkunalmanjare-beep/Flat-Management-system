package com.flatapp.property;

import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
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

@WebMvcTest(PropertyController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class PropertyControllerTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	PropertyService service;

	@MockitoBean
	FlatImporter importer;

	static RequestPostProcessor as(String role, boolean onboarded) {
		return jwt().jwt(j -> {
			j.subject(UUID.randomUUID().toString()).claim("app_role", role);
			if (onboarded) j.claim("org_id", UUID.randomUUID().toString());
		});
	}

	@Test
	void residentsCannotCreateProperties() throws Exception {
		mvc.perform(post("/api/v1/properties").with(as("RESIDENT", true))
				.contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Tower\"}"))
			.andExpect(status().isForbidden())
			.andExpect(jsonPath("$.code").value("FORBIDDEN"));
		verifyNoInteractions(service);
	}

	@Test
	void notOnboardedUsersAreSentToOnboarding() throws Exception {
		mvc.perform(post("/api/v1/properties").with(as("OWNER_ADMIN", false))
				.contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Tower\"}"))
			.andExpect(status().isForbidden())
			.andExpect(jsonPath("$.code").value("NOT_ONBOARDED"));
	}

	@Test
	void pincodeMustBeSixDigits() throws Exception {
		mvc.perform(post("/api/v1/properties").with(as("OWNER_ADMIN", true))
				.contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Tower\",\"pincode\":\"41100\"}"))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.field").value("pincode"));
	}

	@Test
	void flatTypeMustBeKnown() throws Exception {
		mvc.perform(post("/api/v1/flats").with(as("OWNER_ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
				.content("{\"propertyId\":\"" + UUID.randomUUID() + "\",\"number\":\"101\",\"type\":\"VILLA\"}"))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.field").value("type"));
	}

	@Test
	void importTemplateIsPublic() throws Exception {
		mvc.perform(get("/api/v1/flats/import-template"))
			.andExpect(status().isOk())
			.andExpect(header().string("Content-Disposition", org.hamcrest.Matchers.containsString("flats-import-template.xlsx")));
	}

	@Test
	void residentsCannotImportFlats() throws Exception {
		mvc.perform(multipart("/api/v1/properties/" + UUID.randomUUID() + "/flats/import")
				.file("file", new byte[] { 1 }).with(as("RESIDENT", true)))
			.andExpect(status().isForbidden());
		verifyNoInteractions(importer);
	}

	@Test
	void bulkFlatsAreEachCheckedAndCapped() throws Exception {
		String url = "/api/v1/properties/" + UUID.randomUUID() + "/flats/bulk";
		String one = "{\"number\":\"101\",\"floor\":1,\"type\":\"1BHK\"}";
		for (String flats : new String[] { "", one.replace("1BHK", "VILLA"), one.replace("101", ""),
				String.join(",", java.util.Collections.nCopies(301, one)) }) {
			mvc.perform(post(url).with(as("OWNER_ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
					.content("{\"flats\":[" + flats + "]}"))
				.andExpect(status().isBadRequest());
		}
		String ok = "{\"flats\":[" + one + "]}";
		mvc.perform(post(url).with(as("RESIDENT", true)).contentType(MediaType.APPLICATION_JSON).content(ok))
			.andExpect(status().isForbidden());
		verifyNoInteractions(service);
		mvc.perform(post(url).with(as("OWNER_ADMIN", true)).contentType(MediaType.APPLICATION_JSON).content(ok))
			.andExpect(status().isCreated());
	}

	@Test
	void blockRenameNeedsANameAndAnAdmin() throws Exception {
		String url = "/api/v1/blocks/" + UUID.randomUUID();
		for (String name : new String[] { "", " ", "x".repeat(41) }) {
			mvc.perform(put(url).with(as("OWNER_ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
					.content("{\"name\":\"" + name + "\"}"))
				.andExpect(status().isBadRequest())
				.andExpect(jsonPath("$.field").value("name"));
		}
		mvc.perform(put(url).with(as("RESIDENT", true)).contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Wing B\"}"))
			.andExpect(status().isForbidden());
		mvc.perform(delete(url).with(as("RESIDENT", true))).andExpect(status().isForbidden());
		verifyNoInteractions(service);
		mvc.perform(put(url).with(as("OWNER_ADMIN", true)).contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Wing B\"}"))
			.andExpect(status().isNoContent());
		mvc.perform(delete(url).with(as("OWNER_ADMIN", true))).andExpect(status().isNoContent());
	}

}
