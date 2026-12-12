package com.flatapp.agreement;

import java.math.BigDecimal;
import java.time.LocalDate;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;

/**
 * What the registration portal asks for (ADR-044). Aadhaar / PAN numbers are never stored in full (same rule as KYC):
 * last 4 only; the operator reads the number from the uploaded scan. {@code *Key} fields are Storage keys.
 */
public final class AgreementForm {

	private AgreementForm() {
	}

	static final String MOBILE = "^\\+91[6-9]\\d{9}$";

	static final String LAST4 = "^[0-9A-Z]{4}$";

	/** Owner (licensor) or tenant (licensee). {@code addressProofKey}: tenant only. */
	public record Person(
			@NotBlank @Size(max = 120) String name,
			@NotNull @Pattern(regexp = MOBILE, message = "Enter a 10-digit Indian mobile number") String mobile,
			@Email @Size(max = 120) String email,
			@NotNull @Past LocalDate dateOfBirth,
			@Size(max = 60) String occupation,
			@NotBlank @Size(max = 300) String address,
			@NotNull @Pattern(regexp = LAST4, message = "Last 4 characters of the Aadhaar number") String aadhaarLast4,
			@NotNull @Pattern(regexp = LAST4, message = "Last 4 characters of the PAN") String panLast4,
			@NotBlank String aadhaarKey,
			@NotBlank String panKey,
			@NotBlank String photoKey,
			String addressProofKey) {
	}

	public record Witness(
			@NotBlank @Size(max = 120) String name,
			@NotBlank @Size(max = 300) String address,
			@NotNull @Pattern(regexp = MOBILE, message = "Enter a 10-digit Indian mobile number") String mobile,
			@NotNull @Pattern(regexp = LAST4, message = "Last 4 characters of the Aadhaar number") String aadhaarLast4,
			@NotBlank String aadhaarKey,
			String photoKey) {
	}

	/** Ownership proof and electricity bill of one property, reused for all its flats. */
	public record PropertyDocs(
			@NotNull @Pattern(regexp = "SALE_DEED|INDEX_II|TAX_RECEIPT") String proofType,
			@NotBlank String ownershipKey,
			@NotBlank String electricityKey) {
	}

	public record Terms(
			@NotNull LocalDate startDate,
			@NotNull LocalDate endDate,
			@NotNull @Min(1) @Max(60) Integer months,
			@NotNull @PositiveOrZero BigDecimal rent,
			@NotNull @PositiveOrZero BigDecimal deposit,
			@NotNull @Pattern(regexp = "RESIDENTIAL|COMMERCIAL") String purpose,
			@Min(0) @Max(60) Integer lockInMonths,
			@Min(0) @Max(12) Integer noticeMonths,
			@NotNull @Pattern(regexp = "INCLUDED|TENANT|NONE") String maintenance,
			@PositiveOrZero BigDecimal maintenanceAmount) {
	}

	/** Saved once per organization. */
	public record Profile(@Valid @NotNull Person owner, @Valid @NotNull Witness witness) {
	}

	/** Copied into the agreement when the owner sends it. */
	public record OwnerPart(Terms terms, Person owner, Witness witness, PropertyDocs property) {
	}

	public record TenantPart(@Valid @NotNull Person tenant, @Valid @NotNull Witness witness) {
	}

}
