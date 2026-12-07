package com.flatapp.config;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

/**
 * Supabase JWTs (checked against Supabase JWKS, see application.properties).
 * Business role comes from the custom claim {@code app_role} (ADR-016) and becomes
 * {@code ROLE_<app_role>}, e.g. {@code ROLE_OWNER_ADMIN}.
 */
@Configuration
class SecurityConfig {

	@Bean
	SecurityFilterChain securityFilterChain(HttpSecurity http,
			@Value("${app.cors.allowed-origins}") List<String> allowedOrigins, ObjectProvider<JdbcClient> jdbc) throws Exception {
		CorsConfiguration cors = new CorsConfiguration();
		cors.setAllowedOriginPatterns(allowedOrigins); // patterns: dev allows any localhost port
		cors.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE"));
		cors.setAllowedHeaders(List.of("Authorization", "Content-Type", "Idempotency-Key"));
		UrlBasedCorsConfigurationSource corsSource = new UrlBasedCorsConfigurationSource();
		corsSource.registerCorsConfiguration("/api/**", cors);

		return http
			.cors(c -> c.configurationSource(corsSource))
			// Stateless bearer-token API: no session, no cookies, so no CSRF token.
			.csrf(csrf -> csrf.disable())
			.sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
			.authorizeHttpRequests(auth -> auth
				.requestMatchers("/actuator/health/**", "/v3/api-docs/**", "/swagger-ui/**", "/swagger-ui.html", "/api/v1/flats/import-template", "/api/v1/webhooks/**", "/api/v1/resident/login").permitAll()
				.anyRequest().authenticated())
			.oauth2ResourceServer(rs -> rs.jwt(jwt -> jwt.jwtAuthenticationConverter(token -> appRoleConverter().convert(withOrgClaims(token, jdbc.getIfAvailable())))))
			.build();
	}

	/** Found users, remembered for 60 s (the lookup would otherwise cost a ~300 ms round trip on every call). Misses are not cached. */
	private static final Map<String, Map.Entry<java.time.Instant, Map<String, Object>>> CLAIMS = new java.util.concurrent.ConcurrentHashMap<>();

	/**
	 * ADR-025: a token without org claims (hook not enabled, or issued before onboarding) gets
	 * org_id / app_role from the caller's own active users row, the same lookup the hook does.
	 */
	static Jwt withOrgClaims(Jwt jwt, JdbcClient jdbc) {
		if (jwt.hasClaim("app_role") || jdbc == null) return jwt; // null: web-slice tests, no DB
		var hit = CLAIMS.get(jwt.getSubject());
		Optional<Map<String, Object>> user = hit != null && hit.getKey().isAfter(java.time.Instant.now()) ? Optional.of(hit.getValue()) : jdbc
			.sql("select org_id, role from public.users where id = ?::uuid and active and deleted_at is null")
			.param(jwt.getSubject())
			.query()
			.listOfRows()
			.stream()
			.findFirst();
		if (user.isEmpty()) return jwt; // not onboarded yet
		CLAIMS.put(jwt.getSubject(), Map.entry(java.time.Instant.now().plusSeconds(60), user.get()));
		return Jwt.withTokenValue(jwt.getTokenValue())
			.headers(h -> h.putAll(jwt.getHeaders()))
			.claims(c -> {
				c.putAll(jwt.getClaims());
				if (user.get().get("org_id") != null) c.put("org_id", user.get().get("org_id").toString());
				c.put("app_role", user.get().get("role"));
				c.put("user_id", jwt.getSubject());
			})
			.build();
	}

	static JwtAuthenticationConverter appRoleConverter() {
		JwtGrantedAuthoritiesConverter roles = new JwtGrantedAuthoritiesConverter();
		roles.setAuthoritiesClaimName("app_role");
		roles.setAuthorityPrefix("ROLE_");
		JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
		converter.setJwtGrantedAuthoritiesConverter(roles);
		return converter;
	}

}
