package com.flatapp.ops;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** ADR-041 Super Admin endpoints (P1-OPS-01/02, 05..08). Every one needs SUPER_ADMIN (P1-OPS-09 owner invites too). */
@RestController
@RequestMapping("/api/v1")
class OpsController {

	record Reason(@NotBlank @Size(max = 300) String reason) {
	}

	record OrgStatus(@NotNull @Pattern(regexp = "ACTIVE|SUSPENDED") String status, @NotBlank @Size(max = 300) String reason) {
	}

	record AnnouncementRequest(@NotBlank @Size(max = 500) String message, @Size(max = 20) String planCode, Instant startsAt,
			@NotNull Instant endsAt) {
	}

	record OwnerInviteRequest(@NotBlank @Size(max = 120) String name,
			@Email @Size(max = 254) String email,
			@Pattern(regexp = "^\\+91[6-9]\\d{9}$", message = "Enter a 10-digit Indian mobile number") String phone,
			@NotBlank @Size(max = 20) String planCode, java.time.LocalDate validTill) {
	}

	private final OpsService ops;

	OpsController(OpsService ops) {
		this.ops = ops;
	}

	@GetMapping("/ops/dashboard")
	OpsService.Dashboard dashboard(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return ops.dashboard();
	}

	@GetMapping("/ops/organizations")
	List<OpsService.OrgRow> organizations(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String q,
			@RequestParam(required = false) String plan, @RequestParam(required = false) String status) {
		Tenant.superAdmin(jwt);
		return ops.organizations(q, plan, status);
	}

	@GetMapping("/ops/organizations/{id}")
	OpsService.OrgDetail organization(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		return ops.organization(id);
	}

	@GetMapping("/ops/organizations/{id}/activity")
	List<OpsService.Activity> activity(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		return ops.activity(id);
	}

	@PutMapping("/ops/organizations/{id}/status")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void setStatus(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OrgStatus r) {
		ops.setOrgStatus(Tenant.superAdmin(jwt), id, r.status(), r.reason().trim());
	}

	@GetMapping("/ops/users")
	List<OpsService.UserRow> users(@AuthenticationPrincipal Jwt jwt, @RequestParam String q) {
		Tenant.superAdmin(jwt);
		return ops.users(q);
	}

	@PostMapping("/ops/users/{id}/disable")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void disable(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason r) {
		ops.setUserActive(Tenant.superAdmin(jwt), id, false, r.reason().trim());
	}

	@PostMapping("/ops/users/{id}/enable")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void enable(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason r) {
		ops.setUserActive(Tenant.superAdmin(jwt), id, true, r.reason().trim());
	}

	/** POST, not DELETE: it carries a reason in the body. */
	@PostMapping("/ops/users/{id}/remove")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason r) {
		ops.removeResident(Tenant.superAdmin(jwt), id, r.reason().trim());
	}

	@GetMapping("/ops/announcements")
	List<OpsService.Announcement> announcements(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return ops.announcements();
	}

	@PostMapping("/ops/announcements")
	@ResponseStatus(HttpStatus.CREATED)
	Map<String, UUID> createAnnouncement(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AnnouncementRequest r) {
		return Map.of("id", ops.saveAnnouncement(Tenant.superAdmin(jwt), null, r.message(), r.planCode(), r.startsAt(), r.endsAt()));
	}

	@PutMapping("/ops/announcements/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateAnnouncement(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AnnouncementRequest r) {
		ops.saveAnnouncement(Tenant.superAdmin(jwt), id, r.message(), r.planCode(), r.startsAt(), r.endsAt());
	}

	@DeleteMapping("/ops/announcements/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void deleteAnnouncement(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		ops.deleteAnnouncement(id);
	}

	/** P1-OPS-09: owner invites (ADR-042). */
	@GetMapping("/ops/owner-invites")
	List<OpsService.OwnerInvite> ownerInvites(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return ops.ownerInvites();
	}

	@PostMapping("/ops/owner-invites")
	@ResponseStatus(HttpStatus.CREATED)
	OpsService.Sent invite(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody OwnerInviteRequest r) {
		return ops.inviteOwner(Tenant.superAdmin(jwt), r.name().trim(), r.email(), r.phone(), r.planCode(), r.validTill());
	}

	@PostMapping("/ops/owner-invites/{id}/resend")
	OpsService.Sent resend(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		return ops.resendInvite(id);
	}

	/** POST, not DELETE: it carries a reason in the body. */
	@PostMapping("/ops/owner-invites/{id}/revoke")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void revoke(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason r) {
		ops.revokeInvite(Tenant.superAdmin(jwt), id, r.reason().trim());
	}

	/** Owners and staff close a banner in the admin website. */
	@PostMapping("/announcements/{id}/dismiss")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void dismiss(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		ops.dismiss(Tenant.admin(jwt).userId(), id);
	}

}
