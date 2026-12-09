package com.flatapp.config;

import java.util.UUID;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import com.flatapp.auth.AccountService;
import com.flatapp.common.ApiException;
import com.flatapp.platform.OrganizationService;

/**
 * P1-OPS-02: users of a suspended organization get 403 ORG_SUSPENDED on every API call
 * (they can still sign in and read {@code /me}, which tells the app to show the "suspended" page).
 */
@Configuration
class WebConfig implements WebMvcConfigurer {

	private final ObjectProvider<OrganizationService> organizations;
	private final ObjectProvider<AccountService> accounts;

	WebConfig(ObjectProvider<OrganizationService> organizations, ObjectProvider<AccountService> accounts) {
		this.organizations = organizations;
		this.accounts = accounts;
	}

	@Override
	public void addInterceptors(InterceptorRegistry registry) {
		registry.addInterceptor(new HandlerInterceptor() {
			@Override
			public boolean preHandle(HttpServletRequest req, HttpServletResponse res, Object handler) {
				OrganizationService orgs = organizations.getIfAvailable();
				var auth = SecurityContextHolder.getContext().getAuthentication();
				if (orgs != null && auth != null && auth.getPrincipal() instanceof Jwt jwt && jwt.getClaimAsString("org_id") != null
						&& !orgs.isActive(UUID.fromString(jwt.getClaimAsString("org_id")))) {
					throw new ApiException(HttpStatus.FORBIDDEN, "ORG_SUSPENDED",
							"This account is suspended. Contact support to reactivate it.");
				}
				return true;
			}
		}).addPathPatterns("/api/v1/**").excludePathPatterns("/api/v1/me", "/api/v1/webhooks/**", "/api/v1/ops/**");
		// ADR-041: a login the operator disabled or removed stops at once, even with a token that hasn't expired yet
		registry.addInterceptor(new HandlerInterceptor() {
			@Override
			public boolean preHandle(HttpServletRequest req, HttpServletResponse res, Object handler) {
				AccountService users = accounts.getIfAvailable();
				var auth = SecurityContextHolder.getContext().getAuthentication();
				if (users != null && auth != null && auth.getPrincipal() instanceof Jwt jwt && users.isDisabled(UUID.fromString(jwt.getSubject()))) {
					throw new ApiException(HttpStatus.FORBIDDEN, "ACCOUNT_DISABLED", "This login is disabled. Contact support.");
				}
				return true;
			}
		}).addPathPatterns("/api/v1/**").excludePathPatterns("/api/v1/webhooks/**");
	}

}
