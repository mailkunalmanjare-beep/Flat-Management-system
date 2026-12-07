package com.flatapp.notice;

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
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-NOT-01/02. The notice list and message log read the Data API. */
@RestController
@RequestMapping("/api/v1/notices")
class NoticeController {

	record NoticeRequest(
			@NotBlank @Size(max = 120) String title,
			@NotBlank @Size(max = 1000) String body,
			@NotNull @Pattern(regexp = "ALL|PROPERTY|FLATS") String audience,
			UUID propertyId,
			@Size(max = 2000) List<UUID> flatIds,
			@NotNull List<@Pattern(regexp = "SMS|WHATSAPP|PUSH") String> channels,
			@Pattern(regexp = "GENERAL|MAINTENANCE|MEETING|BILLING") String category) {
	}

	record Created(UUID id) {
	}

	private final NoticeService service;

	NoticeController(NoticeService service) {
		this.service = service;
	}

	@PostMapping
	@ResponseStatus(HttpStatus.CREATED)
	Created publish(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody NoticeRequest req) {
		return new Created(service.publish(Tenant.admin(jwt), req));
	}

	@DeleteMapping("/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.remove(Tenant.admin(jwt), id);
	}

}
