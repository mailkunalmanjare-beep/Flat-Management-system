package com.flatapp.resident;

import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** Admin website additions for Phase 2 (P2-ADM-01..03). Lists read the Data API. */
@RestController
@RequestMapping("/api/v1")
class ResidentAdminController {

	/** ADR-033: the name the tenant will type (case-sensitive) and their mobile; both default to the occupant's. */
	record InviteRequest(@Size(max = 100) String name,
			@Pattern(regexp = ResidentController.PHONE, message = "Enter a 10-digit Indian mobile number") String phone) {
	}

	record Decision(boolean approve, @Size(max = 1000) String note) {
	}

	private final InviteService invites;
	private final ResidentService residents;

	ResidentAdminController(InviteService invites, ResidentService residents) {
		this.invites = invites;
		this.residents = residents;
	}

	/** P2-RES-01: returns the PIN to give the tenant (shown once). */
	@PostMapping("/occupants/{occupantId}/invite")
	@ResponseStatus(HttpStatus.CREATED)
	InviteService.InviteLink invite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID occupantId,
			@Valid @RequestBody(required = false) InviteRequest r) {
		return invites.invite(Tenant.admin(jwt), occupantId, r == null ? null : r.name(), r == null ? null : r.phone());
	}

	/** P2-RES-05: a new PIN for a tenant who forgot theirs or got locked out. */
	@PostMapping("/invites/{id}/reset-pin")
	InviteService.InviteLink resetPin(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		return invites.resetPin(Tenant.admin(jwt), id);
	}

	@PostMapping("/invites/{id}/revoke")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void revoke(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		invites.revoke(Tenant.admin(jwt), id);
	}

	@PostMapping("/lease-requests/{id}/decide")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void decide(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Decision d) {
		residents.decideLeaseRequest(Tenant.admin(jwt), id, d.approve(), d.note());
	}

	@PostMapping("/documents/{id}/review")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void review(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestBody Decision d) {
		residents.reviewDocument(Tenant.admin(jwt), id, d.approve());
	}

}
