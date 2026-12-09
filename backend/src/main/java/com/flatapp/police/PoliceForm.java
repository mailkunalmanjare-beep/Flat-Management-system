package com.flatapp.police;

import java.time.LocalDate;
import java.util.List;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/**
 * The application, modelled on the state police "Tenant Information" form (ADR-043). ID numbers are never stored in
 * full (same rule as KYC): type + last 4; the operator reads the number from the uploaded scan.
 */
public final class PoliceForm {

	private PoliceForm() {
	}

	static final String MOBILE = "^\\+91[6-9]\\d{9}$";

	static final String ID_TYPES = "AADHAAR|PAN|PASSPORT|VOTER_ID|DRIVING_LICENCE";

	public record Personal(
			@NotBlank @Size(max = 60) String firstName,
			@Size(max = 60) String middleName,
			@Size(max = 60) String lastName,
			@NotBlank @Size(max = 120) String relativeName,
			@NotNull @Pattern(regexp = "S_O|D_O|W_O|C_O") String relationType,
			@NotNull @Pattern(regexp = MOBILE, message = "Enter a 10-digit Indian mobile number") String mobile,
			@NotNull @Pattern(regexp = "RESIDENTIAL|COMMERCIAL") String purpose,
			@NotBlank @Size(max = 60) String occupation,
			@NotNull @Pattern(regexp = "M|F|T") String gender,
			@NotNull @Past LocalDate dateOfBirth) {
	}

	/** {@code from}/{@code to}: only for the previous address (date of occupancy / leaving). */
	public record Address(
			@Size(max = 40) String houseNo,
			@Size(max = 120) String street,
			@Size(max = 120) String colony,
			@NotBlank @Size(max = 80) String city,
			@Size(max = 80) String tehsil,
			@NotBlank @Size(max = 60) String state,
			@NotBlank @Size(max = 80) String district,
			@NotBlank @Size(max = 120) String policeStation,
			@Pattern(regexp = "^[1-9]\\d{5}$", message = "Enter a 6-digit pincode") String pincode,
			LocalDate from,
			LocalDate to) {
	}

	public record FamilyMember(
			@NotBlank @Size(max = 60) String firstName,
			@Size(max = 60) String middleName,
			@Size(max = 60) String lastName,
			@NotBlank @Size(max = 40) String relationship,
			@NotNull @Past LocalDate dateOfBirth,
			@Pattern(regexp = MOBILE, message = "Enter a 10-digit Indian mobile number") String mobile,
			@Pattern(regexp = ID_TYPES) String idType,
			@Pattern(regexp = "^[0-9A-Z]{4}$", message = "Last 4 characters of the ID") String idLast4) {
	}

	public record Details(
			@Valid @NotNull Personal personal,
			@Valid @NotNull Address present,
			@Valid Address previous,      // optional, like the portal
			@Valid @NotNull Address permanent,
			@Valid @Size(max = 20) List<FamilyMember> family,
			@NotNull @Pattern(regexp = ID_TYPES) String idType,
			@NotNull @Pattern(regexp = "^[0-9A-Z]{4}$", message = "Last 4 characters of the ID") String idLast4) {
	}

}
