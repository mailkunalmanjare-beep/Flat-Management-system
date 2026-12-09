package com.flatapp.police;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;
import com.flatapp.file.FileService;

/** ADR-043: resident applies, owner watches (reads via the Data API), only the operator decides. */
@RestController
@RequestMapping("/api/v1")
class PoliceVerificationController {

	record SubmitRequest(@NotNull UUID flatId, @Valid @NotNull PoliceForm.Details details, @NotBlank String photoKey,
			@NotBlank String idDocKey) {
	}

	record CertificateUploadRequest(@NotBlank String contentType, @Positive long size) {
	}

	record ApproveRequest(@NotBlank String certificateKey) {
	}

	record RejectRequest(@NotBlank @Size(max = 300) String reason) {
	}

	private final PoliceVerificationService service;

	PoliceVerificationController(PoliceVerificationService service) {
		this.service = service;
	}

	// --- resident (P2-RNT-10) ---

	@GetMapping("/resident/police-verification")
	PoliceVerificationService.ResidentView mine(@AuthenticationPrincipal Jwt jwt, @RequestParam UUID flatId) {
		return service.forResident(Tenant.resident(jwt), flatId);
	}

	@PostMapping("/resident/police-verification")
	@ResponseStatus(HttpStatus.CREATED)
	Map<String, UUID> submit(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SubmitRequest r) {
		return Map.of("id", service.submit(Tenant.resident(jwt), r.flatId(), r.details(), r.photoKey(), r.idDocKey()));
	}

	// --- owner (P1-ADM-12) ---

	@PostMapping("/police-verifications/{id}/seen")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void seen(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.seen(Tenant.admin(jwt), id);
	}

	// --- operator (P1-OPS-10) ---

	@GetMapping("/ops/police-verifications")
	List<PoliceVerificationService.OpsRow> list(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
		Tenant.superAdmin(jwt);
		return service.list(status == null || status.isBlank() ? null : status);
	}

	@GetMapping("/ops/police-verifications/waiting")
	Map<String, Long> waiting(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return Map.of("count", service.waiting());
	}

	@GetMapping("/ops/police-verifications/{id}")
	PoliceVerificationService.OpsDetail detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		return service.detail(id);
	}

	@GetMapping("/ops/police-verifications/{id}/file")
	Map<String, String> file(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam String key) {
		Tenant.superAdmin(jwt);
		return Map.of("url", service.fileUrl(id, key));
	}

	@PostMapping("/ops/police-verifications/{id}/certificate-url")
	FileService.UploadUrl certificateUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CertificateUploadRequest r) {
		Tenant.superAdmin(jwt);
		return service.certificateUploadUrl(id, r.contentType(), r.size());
	}

	@PostMapping("/ops/police-verifications/{id}/approve")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ApproveRequest r) {
		service.approve(Tenant.superAdmin(jwt), id, r.certificateKey());
	}

	@PostMapping("/ops/police-verifications/{id}/reject")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RejectRequest r) {
		service.reject(Tenant.superAdmin(jwt), id, r.reason().trim());
	}

}
