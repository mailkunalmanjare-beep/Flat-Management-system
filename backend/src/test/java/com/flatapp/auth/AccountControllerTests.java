package com.flatapp.auth;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import com.flatapp.platform.InvoiceDetails;
import com.flatapp.platform.Organization;
import com.flatapp.platform.OrganizationService;

@WebMvcTest(AccountController.class)
@ComponentScan(basePackages = "com.flatapp.config")
class AccountControllerTests {

	static final UUID USER = UUID.fromString("00000000-0000-0000-0000-0000000000a1");
	static final UUID ORG = UUID.fromString("00000000-0000-0000-0000-00000000000a");

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@MockitoBean
	AccountService accounts;

	@MockitoBean
	OrganizationService organizations;

	static final String VALID = """
			{"name":"Asha Patil","phone":"+919876543210","organizationName":"Sunrise Rentals",
			 "invoice":{"dueDay":5,"invoicePrefix":"INV","receiptPrefix":"RCP","upiId":"asha@okaxis"}}""";

	@Test
	void onboardCreatesOrganization() throws Exception {
		Organization org = Mockito.mock(Organization.class);
		given(org.getId()).willReturn(ORG);
		given(accounts.onboard(eq(USER), eq("asha@test.local"), isNull(), eq("Asha Patil"), eq("+919876543210"),
				eq("Sunrise Rentals"), any(InvoiceDetails.class))).willReturn(org);

		mvc.perform(post("/api/v1/onboarding").with(owner()).contentType(MediaType.APPLICATION_JSON).content(VALID))
			.andExpect(status().isCreated())
			.andExpect(jsonPath("$.organizationId").value(ORG.toString()));
	}

	@Test
	void onboardWithoutInvoiceDetailsUsesDefaults() throws Exception {
		Organization org = Mockito.mock(Organization.class);
		given(org.getId()).willReturn(ORG);
		given(accounts.onboard(eq(USER), eq("asha@test.local"), isNull(), eq("Asha Patil"), eq("+919876543210"),
				eq("Sunrise Rentals"), eq(InvoiceDetails.DEFAULTS))).willReturn(org);

		mvc.perform(post("/api/v1/onboarding").with(owner()).contentType(MediaType.APPLICATION_JSON)
				.content("""
						{"name":"Asha Patil","phone":"+919876543210","organizationName":"Sunrise Rentals"}"""))
			.andExpect(status().isCreated())
			.andExpect(jsonPath("$.organizationId").value(ORG.toString()));
	}

	@Test
	void onboardRejectsBadPhone() throws Exception {
		mvc.perform(post("/api/v1/onboarding").with(owner()).contentType(MediaType.APPLICATION_JSON)
				.content(VALID.replace("+919876543210", "12345")))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.code").value("VALIDATION_FAILED"))
			.andExpect(jsonPath("$.field").value("phone"));
		verify(accounts).isDisabled(org.mockito.ArgumentMatchers.any()); // ADR-041 login check only, nothing saved
		org.mockito.Mockito.verifyNoMoreInteractions(accounts);
	}

	@Test
	void onboardRejectsDueDayOutsideOneTo28() throws Exception {
		mvc.perform(post("/api/v1/onboarding").with(owner()).contentType(MediaType.APPLICATION_JSON)
				.content(VALID.replace("\"dueDay\":5", "\"dueDay\":31")))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.field").value("invoice.dueDay"));
	}

	@Test
	void meBeforeOnboarding() throws Exception {
		given(accounts.find(USER)).willReturn(Optional.empty());

		mvc.perform(get("/api/v1/me").with(owner()))
			.andExpect(status().isOk())
			.andExpect(jsonPath("$.onboarded").value(false))
			.andExpect(jsonPath("$.email").value("asha@test.local"))
			.andExpect(jsonPath("$.invite").doesNotExist());
	}

	@Test
	void meShowsTheOwnerInvite() throws Exception {
		given(accounts.find(USER)).willReturn(Optional.empty());
		given(accounts.invite("asha@test.local", null))
			.willReturn(Optional.of(new OwnerInvites.Invite(UUID.randomUUID(), "Asha", "PRO", null)));

		mvc.perform(get("/api/v1/me").with(owner()))
			.andExpect(jsonPath("$.invite.name").value("Asha"))
			.andExpect(jsonPath("$.invite.planCode").value("PRO"));
	}

	@Test
	void meNeedsToken() throws Exception {
		mvc.perform(get("/api/v1/me")).andExpect(status().isUnauthorized());
	}

	private static org.springframework.test.web.servlet.request.RequestPostProcessor owner() {
		return jwt().jwt(j -> j.subject(USER.toString()).claim("email", "asha@test.local"));
	}

}
