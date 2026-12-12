package com.flatapp.agreement;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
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
import com.flatapp.file.FileService;

import tools.jackson.databind.JsonNode;

/** ADR-044: the owner starts, the main tenant completes, only the operator registers or rejects. */
@RestController
@RequestMapping("/api/v1")
class RentAgreementController {

	record CreateRequest(@NotNull UUID flatId, @Valid @NotNull AgreementForm.Terms terms, @Valid AgreementForm.Witness witness) {
	}

	record UpdateRequest(@Valid @NotNull AgreementForm.Terms terms, @Valid AgreementForm.Witness witness) {
	}

	record UploadRequest(@NotBlank String contentType, @Positive long size) {
	}

	record RegisterRequest(@NotBlank String agreementKey) {
	}

	record RejectRequest(@NotBlank @Size(max = 300) String reason, @NotNull @Pattern(regexp = "OWNER|TENANT") String fixBy) {
	}

	private final RentAgreementService service;

	RentAgreementController(RentAgreementService service) {
		this.service = service;
	}

	// --- owner (P1-ADM-13) ---

	@GetMapping("/rent-agreements/profile")
	JsonNode profile(@AuthenticationPrincipal Jwt jwt) {
		return service.profile(Tenant.admin(jwt));
	}

	@PutMapping("/rent-agreements/profile")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void saveProfile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AgreementForm.Profile r) {
		service.saveProfile(Tenant.admin(jwt), r);
	}

	@PutMapping("/rent-agreements/profile/properties/{propertyId}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void savePropertyDocs(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID propertyId, @Valid @RequestBody AgreementForm.PropertyDocs r) {
		service.savePropertyDocs(Tenant.admin(jwt), propertyId, r);
	}

	@GetMapping("/rent-agreements/prefill")
	RentAgreementService.Prefill prefill(@AuthenticationPrincipal Jwt jwt, @RequestParam UUID flatId) {
		return service.prefill(Tenant.admin(jwt), flatId);
	}

	@PostMapping("/rent-agreements")
	@ResponseStatus(HttpStatus.CREATED)
	Map<String, UUID> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateRequest r) {
		return Map.of("id", service.create(Tenant.admin(jwt), r.flatId(), r.terms(), r.witness()));
	}

	@PutMapping("/rent-agreements/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void update(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateRequest r) {
		service.update(Tenant.admin(jwt), id, r.terms(), r.witness());
	}

	@PostMapping("/rent-agreements/{id}/cancel")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.cancel(Tenant.admin(jwt), id);
	}

	@PostMapping("/rent-agreements/{id}/seen")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void seen(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.seen(Tenant.admin(jwt), id);
	}

	// --- resident (P2-RNT-11) ---

	@GetMapping("/resident/rent-agreement")
	RentAgreementService.ResidentView mine(@AuthenticationPrincipal Jwt jwt, @RequestParam UUID flatId) {
		return service.forResident(Tenant.resident(jwt), flatId);
	}

	@PostMapping("/resident/rent-agreement/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void submit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AgreementForm.TenantPart r) {
		service.submit(Tenant.resident(jwt), id, r);
	}

	// --- operator (P1-OPS-11) ---

	@GetMapping("/ops/rent-agreements")
	List<RentAgreementService.OpsRow> list(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
		Tenant.superAdmin(jwt);
		return service.list(status == null || status.isBlank() ? null : status);
	}

	@GetMapping("/ops/rent-agreements/waiting")
	Map<String, Long> waiting(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return Map.of("count", service.waiting());
	}

	@GetMapping("/ops/rent-agreements/{id}")
	RentAgreementService.OpsDetail detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant.superAdmin(jwt);
		return service.detail(id);
	}

	@GetMapping("/ops/rent-agreements/{id}/file")
	Map<String, String> file(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam String key) {
		Tenant.superAdmin(jwt);
		return Map.of("url", service.fileUrl(id, key));
	}

	@PostMapping("/ops/rent-agreements/{id}/in-process")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void inProcess(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.inProcess(Tenant.superAdmin(jwt), id);
	}

	@PostMapping("/ops/rent-agreements/{id}/agreement-url")
	FileService.UploadUrl agreementUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UploadRequest r) {
		Tenant.superAdmin(jwt);
		return service.agreementUploadUrl(id, r.contentType(), r.size());
	}

	@PostMapping("/ops/rent-agreements/{id}/register")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void register(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RegisterRequest r) {
		service.register(Tenant.superAdmin(jwt), id, r.agreementKey());
	}

	@PostMapping("/ops/rent-agreements/{id}/reject")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RejectRequest r) {
		service.reject(Tenant.superAdmin(jwt), id, r.reason().trim(), r.fixBy());
	}

}
