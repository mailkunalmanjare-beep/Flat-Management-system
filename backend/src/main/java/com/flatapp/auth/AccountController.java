package com.flatapp.auth;

import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.platform.InvoiceDetails;
import com.flatapp.platform.Organization;
import com.flatapp.platform.OrganizationService;

@RestController
@RequestMapping("/api/v1")
class AccountController {

	/** Indian mobile in E.164, e.g. +919876543210. */
	static final String PHONE = "^\\+91[6-9]\\d{9}$";

	record OnboardingRequest(
			@NotBlank @Size(max = 100) String name,
			@Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String phone,
			@NotBlank @Size(max = 120) String organizationName,
			@Valid InvoiceDetails invoice) { // optional: omitted → InvoiceDetails.DEFAULTS, edited later in Settings
	}

	record OnboardingResponse(UUID organizationId) {
	}

	record ProfileRequest(
			@NotBlank @Size(max = 100) String name,
			@Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String phone) {
	}

	/** {@code brand} replaces "FlatDesk" in the apps (P1-SET-05); {@code logoUrl} is a 15-minute link, null = FlatDesk mark. */
	record OrgSummary(UUID id, String name, String plan, String brand, String logoUrl) {
	}

	/** P1-OPS-09: who the operator invited and on which plan. */
	record InviteSummary(String name, String planCode) {
	}

	/** {@code onboarded = false} means: show the onboarding screen; {@code invite} pre-fills the name (null = no invite, FREE plan). */
	record Me(UUID userId, String email, boolean onboarded, String name, String phone, String role, OrgSummary organization,
			InviteSummary invite) {
	}

	private final AccountService accounts;
	private final OrganizationService organizations;

	AccountController(AccountService accounts, OrganizationService organizations) {
		this.accounts = accounts;
		this.organizations = organizations;
	}

	/** P1-AUTH-04. */
	@PostMapping("/onboarding")
	@ResponseStatus(HttpStatus.CREATED)
	OnboardingResponse onboard(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody OnboardingRequest req) {
		Organization org = accounts.onboard(userId(jwt), jwt.getClaimAsString("email"), jwt.getClaimAsString("phone"), req.name(), req.phone(),
				req.organizationName(), req.invoice() == null ? InvoiceDetails.DEFAULTS : req.invoice());
		return new OnboardingResponse(org.getId());
	}

	/** P1-AUTH-05. */
	@GetMapping("/me")
	Me me(@AuthenticationPrincipal Jwt jwt) {
		UUID id = userId(jwt);
		return accounts.find(id).map(this::toMe)
			.orElseGet(() -> new Me(id, jwt.getClaimAsString("email"), false, null, null, null, null,
					accounts.invite(jwt.getClaimAsString("email"), jwt.getClaimAsString("phone"))
						.map(i -> new InviteSummary(i.name(), i.planCode())).orElse(null)));
	}

	/** P1-AUTH-05 (photo comes with the file module; password change is done in Supabase Auth). */
	@PutMapping("/me")
	Me updateMe(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProfileRequest req) {
		return toMe(accounts.updateProfile(userId(jwt), req.name(), req.phone()));
	}

	private Me toMe(AppUser u) {
		OrgSummary org = u.getOrgId() == null ? null : organizations.find(u.getOrgId()).map(o -> {
			var b = organizations.brand(o.getId());
			return new OrgSummary(o.getId(), o.getName(), o.getPlanCode(), b.name(), organizations.logoUrl(b, o.getId()));
		}).orElse(null);
		return new Me(u.getId(), u.getEmail(), true, u.getName(), u.getPhone(), u.getRole(), org, null);
	}

	private static UUID userId(Jwt jwt) {
		return UUID.fromString(jwt.getSubject());
	}

}
