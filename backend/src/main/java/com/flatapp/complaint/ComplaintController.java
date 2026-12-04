package com.flatapp.complaint;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-CMP writes (admin). The list with age and the thread read the Data API. */
@RestController
@RequestMapping("/api/v1/complaints")
class ComplaintController {

	static final String CATEGORY = "PLUMBING|ELECTRICAL|CARPENTRY|CLEANING|SECURITY|LIFT|PAINTING|APPLIANCE|OTHER";

	record ComplaintRequest(
			UUID flatId,
			UUID propertyId,
			@NotNull @Pattern(regexp = CATEGORY) String category,
			@Pattern(regexp = "LOW|MEDIUM|HIGH|URGENT") String priority,
			@NotBlank @Size(max = 120) String title,
			@Size(max = 2000) String description,
			@Size(max = 120) String preferredVisit,
			@Size(max = 5) List<String> photoKeys) {
	}

	record StatusRequest(@NotNull @Pattern(regexp = "IN_PROGRESS|RESOLVED|CLOSED|REOPENED") String status, @Size(max = 2000) String note) {
	}

	record CommentRequest(@NotBlank @Size(max = 2000) String body, boolean internal, @Size(max = 5) List<String> fileKeys) {
	}

	record EditRequest(@NotNull @Pattern(regexp = "LOW|MEDIUM|HIGH|URGENT") String priority, @NotNull @Pattern(regexp = CATEGORY) String category) {
	}

	record Created(UUID id) {
	}

	private final ComplaintService service;

	ComplaintController(ComplaintService service) {
		this.service = service;
	}

	@PostMapping
	@ResponseStatus(HttpStatus.CREATED)
	Created create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ComplaintRequest req) {
		return new Created(service.create(Tenant.admin(jwt), req));
	}

	@PutMapping("/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void edit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody EditRequest req) {
		service.update(Tenant.admin(jwt), id, req.priority(), req.category());
	}

	@PostMapping("/{id}/status")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void status(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody StatusRequest req) {
		service.changeStatus(Tenant.admin(jwt), id, req.status(), req.note());
	}

	@PostMapping("/{id}/comments")
	@ResponseStatus(HttpStatus.CREATED)
	Created comment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CommentRequest req) {
		return new Created(service.comment(Tenant.admin(jwt), id, req.body(), req.internal(), req.fileKeys()));
	}

}
