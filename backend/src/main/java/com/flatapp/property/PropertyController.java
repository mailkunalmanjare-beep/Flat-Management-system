package com.flatapp.property;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.io.IOException;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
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
import org.springframework.web.multipart.MultipartFile;

import com.flatapp.common.Tenant;

/** P1-PROP-01..05 and 07 writes. Lists/details are read from the Supabase Data API. */
@RestController
@RequestMapping("/api/v1")
class PropertyController {

	record PropertyRequest(
			@NotBlank @Size(max = 120) String name,
			@Size(max = 300) String address,
			@Size(max = 80) String city,
			@Size(max = 80) String state,
			@Pattern(regexp = "^$|[1-9][0-9]{5}", message = "Enter a 6-digit pincode") String pincode) {
	}

	record BlockRequest(@NotBlank @Size(max = 40) String name) {
	}

	record FlatRequest(
			@NotNull UUID propertyId,
			UUID blockId,
			@NotBlank @Size(max = 20) @Pattern(regexp = "[A-Za-z0-9/ -]+", message = "Use letters, digits, space, / or -") String number,
			@Min(-5) @Max(200) Integer floor,
			@NotNull @Pattern(regexp = "1RK|1BHK|2BHK|3BHK|4BHK|SHOP|OFFICE|OTHER") String type,
			@DecimalMin(value = "1", message = "Area must be more than 0") @DecimalMax("1000000") BigDecimal areaSqft,
			@Pattern(regexp = "VACANT|MAINTENANCE|OCCUPIED") String status) {
	}

	record Created(UUID id) {
	}

	record NewFlat(
			@NotBlank @Size(max = 20) @Pattern(regexp = "[A-Za-z0-9/ -]+", message = "Use letters, digits, space, / or -") String number,
			@Min(-5) @Max(200) Integer floor,
			@NotNull @Pattern(regexp = "1RK|1BHK|2BHK|3BHK|4BHK|SHOP|OFFICE|OTHER") String type) {
	}

	/** All flats go to {@code blockId}, to the block called {@code newBlockName} (created if missing), or to no block. */
	record FlatsRequest(UUID blockId, @Size(max = 40) String newBlockName,
			@NotNull @Size(min = 1, max = 300) List<@NotNull @Valid NewFlat> flats) {
	}

	record CreatedCount(int created) {
	}

	private final PropertyService service;

	private final FlatImporter importer;

	PropertyController(PropertyService service, FlatImporter importer) {
		this.service = service;
		this.importer = importer;
	}

	@PostMapping("/properties")
	@ResponseStatus(HttpStatus.CREATED)
	Created createProperty(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PropertyRequest req) {
		return new Created(service.createProperty(Tenant.admin(jwt), req));
	}

	@PutMapping("/properties/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateProperty(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody PropertyRequest req) {
		service.updateProperty(Tenant.admin(jwt), id, req);
	}

	@DeleteMapping("/properties/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void archiveProperty(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.archiveProperty(Tenant.admin(jwt), id);
	}

	@PostMapping("/properties/{id}/blocks")
	@ResponseStatus(HttpStatus.CREATED)
	Created createBlock(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody BlockRequest req) {
		return new Created(service.createBlock(Tenant.admin(jwt), id, req.name()));
	}

	/** P1-PROP-03. */
	@PutMapping("/blocks/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void renameBlock(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody BlockRequest req) {
		service.renameBlock(Tenant.admin(jwt), id, req.name());
	}

	/** P1-PROP-03: the block and its flats, unless a flat has a tenant. */
	@DeleteMapping("/blocks/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void deleteBlock(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.deleteBlock(Tenant.admin(jwt), id);
	}

	@PostMapping("/flats")
	@ResponseStatus(HttpStatus.CREATED)
	Created createFlat(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody FlatRequest req) {
		return new Created(service.createFlat(Tenant.admin(jwt), req));
	}

	/** P1-PROP-09: a whole building's flats, all or nothing. */
	@PostMapping("/properties/{id}/flats/bulk")
	@ResponseStatus(HttpStatus.CREATED)
	CreatedCount createFlats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody FlatsRequest req) {
		return new CreatedCount(service.createFlats(Tenant.admin(jwt), id, req));
	}

	@PutMapping("/flats/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateFlat(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody FlatRequest req) {
		service.updateFlat(Tenant.admin(jwt), id, req);
	}

	@DeleteMapping("/flats/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void archiveFlat(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.archiveFlat(Tenant.admin(jwt), id);
	}

	/** [offsets] = this flat's own reminder days (−30…30, at most 8); null or empty = the organization's. */
	record RemindersRequest(boolean enabled,
			@jakarta.validation.constraints.Size(max = 8) java.util.List<@jakarta.validation.constraints.NotNull @jakarta.validation.constraints.Min(-30) @jakarta.validation.constraints.Max(30) Integer> offsets) {
	}

	/** P1-NOT-04. */
	@PutMapping("/flats/{id}/reminders")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void setReminders(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @jakarta.validation.Valid @RequestBody RemindersRequest req) {
		service.setReminders(Tenant.admin(jwt), id, req.enabled(), req.offsets());
	}

	@PostMapping("/properties/{id}/flats/import")
	FlatImporter.Result importFlats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam("file") MultipartFile file)
			throws IOException {
		Tenant t = Tenant.admin(jwt);
		try (var in = file.getInputStream()) {
			return importer.run(t, id, in);
		}
	}

	/** Public: an empty template with one example row, no data (SecurityConfig permits it). */
	@GetMapping("/flats/import-template")
	ResponseEntity<byte[]> importTemplate() {
		return ResponseEntity.ok()
			.header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"flats-import-template.xlsx\"")
			.header(HttpHeaders.CONTENT_TYPE, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
			.body(FlatImporter.template());
	}

}
