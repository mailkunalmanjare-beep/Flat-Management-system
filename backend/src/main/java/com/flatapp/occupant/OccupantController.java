package com.flatapp.occupant;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-OCC-01..05 writes. Lists and the flat's occupant/lease tabs read the Data API. */
@RestController
@RequestMapping("/api/v1")
class OccupantController {

	static final String PHONE = "^$|^\\+91[6-9]\\d{9}$";

	record OccupantRequest(
			@NotNull UUID flatId,
			@NotBlank @Size(max = 100) String name,
			@Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String phone,
			@Email @Size(max = 120) String email,
			@NotNull @Pattern(regexp = "TENANT|FAMILY|SELF") String kind,
			@Min(1) @Max(50) Integer membersCount,
			@Pattern(regexp = "^$|AADHAAR|PAN|PASSPORT|DRIVING_LICENCE|VOTER_ID|OTHER") String idProofType,
			@Pattern(regexp = "^$|[0-9A-Za-z]{4}", message = "Enter only the last 4 characters of the ID") String idProofLast4,
			@Size(max = 100) String emergencyName,
			@Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String emergencyPhone,
			@Size(max = 500) String permanentAddress,
			@Size(max = 100) String occupation,
			@Past LocalDate dateOfBirth,
			@Pattern(regexp = "^$|M|F|T") String gender,
			@Size(max = 120) String policeStation,
			@Size(max = 60) String policeVerificationRef,
			@Pattern(regexp = "^$|NOT_STARTED|APPLIED|VERIFIED|REJECTED") String policeVerificationStatus,
			LocalDate policeVerifiedOn) {
	}

	record AadhaarRequest(@NotBlank @Size(max = 300) String fileKey) {
	}

	record LeaseRequest(
			@NotNull UUID flatId,
			@NotNull UUID occupantId,
			@NotNull LocalDate startDate,
			LocalDate endDate,
			@NotNull @DecimalMin("0") @DecimalMax("10000000") BigDecimal monthlyRent,
			@DecimalMin("0") @DecimalMax("100000000") BigDecimal depositAmount,
			@DecimalMin("0") @DecimalMax("100") BigDecimal rentIncreasePct,
			@Min(1) @Max(28) Integer dueDay,
			@Min(0) @Max(15) Integer graceDays) {
	}

	/** Rent, payment day and grace apply from the next bill; bills already made keep their amounts and dates. */
	record LeaseUpdate(LocalDate endDate, @NotNull @DecimalMin("0") @DecimalMax("10000000") BigDecimal monthlyRent,
			@DecimalMin("0") @DecimalMax("100") BigDecimal rentIncreasePct,
			@Min(1) @Max(28) Integer dueDay,
			@Min(0) @Max(15) Integer graceDays) {
	}

	record DocumentRequest(
			@NotNull @Pattern(regexp = "AGREEMENT|ID_PROOF|POLICE_VERIFICATION|PHOTO|OTHER|AADHAAR|PAN|SIGNATURE|PASSPORT") String docType,
			@NotBlank @Size(max = 300) String fileKey,
			@Size(max = 200) String fileName,
			@Pattern(regexp = "^$|[0-9A-Za-z]{4}", message = "Enter only the last 4 characters of the number") String idLast4) {
	}

	record DeductionRequest(@NotBlank @Size(max = 100) String label, @NotNull @DecimalMin("0.01") BigDecimal amount) {
	}

	record Created(UUID id) {
	}

	private final OccupantService service;

	private final com.flatapp.file.FileService files;

	OccupantController(OccupantService service, com.flatapp.file.FileService files) {
		this.files = files;
		this.service = service;
	}

	/** ADR-027: read an uploaded Aadhaar image's QR code to fill the form (admin or resident; own org's files only). */
	@PostMapping("/kyc/aadhaar-qr")
	AadhaarQr.Details readAadhaar(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AadhaarRequest r) {
		if (r.fileKey().endsWith(".pdf")) {
			throw new com.flatapp.common.ApiException(org.springframework.http.HttpStatus.UNPROCESSABLE_CONTENT, "AADHAAR_QR_NOT_FOUND",
					"Auto-fill reads photos (JPG or PNG). Upload a photo of the Aadhaar QR side, or type the details.");
		}
		return AadhaarQr.read(files.read(Tenant.of(jwt).orgId(), r.fileKey()));
	}

	@PostMapping("/occupants")
	@ResponseStatus(HttpStatus.CREATED)
	Created createOccupant(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody OccupantRequest req) {
		return new Created(service.createOccupant(Tenant.admin(jwt), req));
	}

	@PostMapping("/occupants/onboard")
	@ResponseStatus(HttpStatus.CREATED)
	OccupantService.Onboarded onboard(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody OccupantService.OnboardRequest req) {
		if (req.endDate() != null && !req.endDate().isAfter(req.startDate())) {
			throw new com.flatapp.common.ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "End date must be after the start date", "endDate");
		}
		return service.onboard(Tenant.admin(jwt), req);
	}

	@PutMapping("/occupants/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateOccupant(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OccupantRequest req) {
		service.updateOccupant(Tenant.admin(jwt), id, req);
	}

	@DeleteMapping("/occupants/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void removeOccupant(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.removeOccupant(Tenant.admin(jwt), id);
	}

	@PostMapping("/leases")
	@ResponseStatus(HttpStatus.CREATED)
	Created createLease(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody LeaseRequest req) {
		return new Created(service.createLease(Tenant.admin(jwt), req));
	}

	@PutMapping("/leases/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateLease(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody LeaseUpdate req) {
		service.updateLease(Tenant.admin(jwt), id, req);
	}

	@PutMapping("/deposits/{id}/deductions")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void setDeductions(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody List<@Valid DeductionRequest> req) {
		service.setDeductions(Tenant.admin(jwt), id,
				req.stream().map(d -> new OccupantService.Deduction(d.label(), d.amount())).toList());
	}

	@PostMapping("/occupants/{id}/documents")
	@ResponseStatus(HttpStatus.CREATED)
	Created addDocument(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody DocumentRequest req) {
		return new Created(service.addDocument(Tenant.admin(jwt), id, req.docType(), req.fileKey(), req.fileName(), "APPROVED", req.idLast4()));
	}

	@DeleteMapping("/documents/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void removeDocument(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.removeDocument(Tenant.admin(jwt), id);
	}

}
