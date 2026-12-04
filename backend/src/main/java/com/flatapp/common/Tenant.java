package com.flatapp.common;

import java.util.Set;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;

/**
 * Who is calling, from the Supabase JWT claims set by the token hook (ADR-016).
 * Spring's DB role bypasses RLS, so every query on business tables must use {@link #orgId()}
 * (CLAUDE.md rule 3). Repositories take it as an explicit parameter instead of a Hibernate
 * filter: a filter is skipped by {@code findById}, an explicit {@code AndOrgId} is not.
 */
public record Tenant(UUID orgId, UUID userId, String role) {

	private static final Set<String> ADMINS = Set.of("OWNER_ADMIN", "SUB_ADMIN");

	/** Any onboarded user of an organization. */
	public static Tenant of(Jwt jwt) {
		String org = jwt.getClaimAsString("org_id");
		if (org == null) {
			throw new ApiException(HttpStatus.FORBIDDEN, "NOT_ONBOARDED", "Finish setting up your account first");
		}
		return new Tenant(UUID.fromString(org), UUID.fromString(jwt.getSubject()), jwt.getClaimAsString("app_role"));
	}

	/** Only the organization's owner (settings, subscription, audit log). */
	public static Tenant owner(Jwt jwt) {
		Tenant t = of(jwt);
		if (!"OWNER_ADMIN".equals(t.role())) {
			throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "Only the owner can do this");
		}
		return t;
	}

	/** A resident signed in with phone OTP (Phase 2 resident app). */
	public static Tenant resident(Jwt jwt) {
		Tenant t = of(jwt);
		if (!"RESIDENT".equals(t.role())) {
			throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this action");
		}
		return t;
	}

	/**
	 * Operator (P1-OPS). Has no org. TOTP is mandatory (P1-AUTH-06): the session must be {@code aal2}.
	 * Returns the operator's user id.
	 */
	public static UUID superAdmin(Jwt jwt) {
		if (!"SUPER_ADMIN".equals(jwt.getClaimAsString("app_role"))) {
			throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this action");
		}
		if (!"aal2".equals(jwt.getClaimAsString("aal"))) {
			throw new ApiException(HttpStatus.FORBIDDEN, "MFA_REQUIRED", "Sign in with your authenticator code to continue");
		}
		return UUID.fromString(jwt.getSubject());
	}

	/** Owner or sub-admin of an organization (admin website). */
	public static Tenant admin(Jwt jwt) {
		Tenant t = of(jwt);
		if (!ADMINS.contains(t.role())) {
			throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this action");
		}
		return t;
	}

}
