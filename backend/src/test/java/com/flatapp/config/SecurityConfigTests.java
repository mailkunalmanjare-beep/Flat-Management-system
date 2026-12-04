package com.flatapp.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(SecurityConfig.class) // no controllers: only the security rules
@Import(SecurityConfig.class)
class SecurityConfigTests {

	@Autowired
	MockMvc mvc;

	@MockitoBean
	JwtDecoder jwtDecoder;

	@Test
	void apiNeedsToken() throws Exception {
		mvc.perform(get("/api/v1/me")).andExpect(status().isUnauthorized());
	}

	@Test
	void apiAcceptsToken() throws Exception {
		// No controller yet, so 404 means the request got past security.
		mvc.perform(get("/api/v1/me").with(jwt())).andExpect(status().isNotFound());
	}

	@Test
	void apiDocsArePublic() throws Exception {
		mvc.perform(get("/swagger-ui.html")).andExpect(status().is(org.hamcrest.Matchers.not(401)));
	}

	@Test
	void appRoleBecomesSpringRole() {
		Jwt token = Jwt.withTokenValue("t").header("alg", "none")
			.claim("role", "authenticated").claim("app_role", "OWNER_ADMIN")
			.issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(60)).build();

		assertThat(SecurityConfig.appRoleConverter().convert(token).getAuthorities())
			.extracting(a -> a.getAuthority())
			.contains("ROLE_OWNER_ADMIN")
			.noneMatch(a -> a.equals("ROLE_authenticated")); // Supabase's `role` claim is not a business role
	}

}
