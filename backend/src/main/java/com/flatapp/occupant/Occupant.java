package com.flatapp.occupant;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/** Table {@code occupants} (migration 0002b), P1-OCC-01. */
@Entity
@Table(name = "occupants")
class Occupant {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "flat_id", nullable = false, updatable = false)
	UUID flatId;

	@Column(nullable = false)
	String name;

	String phone;

	String email;

	@Column(nullable = false)
	String kind;

	@Column(name = "members_count", nullable = false)
	int membersCount;

	@Column(name = "id_proof_type")
	String idProofType;

	@Column(name = "id_proof_last4")
	String idProofLast4;

	@JdbcTypeCode(SqlTypes.JSON)
	@Column(name = "emergency_contact")
	Map<String, String> emergencyContact;

	@Column(nullable = false)
	String status = "ACTIVE";

	@Column(name = "moved_out_on")
	LocalDate movedOutOn;

	@Column(name = "user_id")
	UUID userId;

	@Column(name = "permanent_address")
	String permanentAddress;

	String occupation;

	@Column(name = "profile_submitted_at")
	Instant profileSubmittedAt;

	/** ADR-036: NOT_SUBMITTED → SUBMITTED → APPROVED | REJECTED, one decision by the owner for the whole KYC. */
	@Column(name = "kyc_status", nullable = false)
	String kycStatus = "NOT_SUBMITTED";

	@Column(name = "kyc_reviewed_at")
	Instant kycReviewedAt;

	@Column(name = "kyc_reviewed_by")
	UUID kycReviewedBy;

	@Column(name = "kyc_reject_reason")
	String kycRejectReason;

	@Column(name = "date_of_birth")
	LocalDate dateOfBirth;

	String gender;

	@Column(name = "police_station")
	String policeStation;

	@Column(name = "police_verification_ref")
	String policeVerificationRef;

	@Column(name = "police_verification_status", nullable = false)
	String policeVerificationStatus = "NOT_STARTED";

	@Column(name = "police_verified_on")
	LocalDate policeVerifiedOn;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	@Version
	int version;

	protected Occupant() {
	}

	Occupant(UUID orgId, UUID flatId, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.flatId = flatId;
		this.createdBy = createdBy;
	}

	/**
	 * Admin add / edit. Name, phone, email and kind always; every other field only when the request carries it
	 * (null = keep), so the short "Add occupant" form never wipes what the tenant filled in through KYC.
	 */
	void apply(OccupantController.OccupantRequest r) {
		name = r.name().trim();
		phone = blank(r.phone());
		email = blank(r.email());
		kind = r.kind();
		if (r.membersCount() != null) {
			membersCount = r.membersCount();
		}
		else if (membersCount < 1) {
			membersCount = 1;
		}
		if (r.idProofType() != null) {
			idProofType = blank(r.idProofType());
		}
		if (r.idProofLast4() != null) {
			idProofLast4 = r.idProofLast4().isBlank() ? null : r.idProofLast4().trim().toUpperCase();
		}
		if (r.emergencyName() != null) {
			emergencyContact = r.emergencyName().isBlank() ? null
					: Map.of("name", r.emergencyName().trim(), "phone", r.emergencyPhone() == null ? "" : r.emergencyPhone());
		}
		if (r.permanentAddress() != null) {
			permanentAddress = blank(r.permanentAddress());
		}
		if (r.occupation() != null) {
			occupation = blank(r.occupation());
		}
		if (r.dateOfBirth() != null) {
			dateOfBirth = r.dateOfBirth();
		}
		if (r.gender() != null) {
			gender = blank(r.gender());
		}
		if (r.policeStation() != null) {
			policeStation = blank(r.policeStation());
		}
		if (r.policeVerificationRef() != null) {
			policeVerificationRef = blank(r.policeVerificationRef());
		}
		if (r.policeVerificationStatus() != null && !r.policeVerificationStatus().isBlank()) {
			policeVerificationStatus = r.policeVerificationStatus();
		}
		if (r.policeVerifiedOn() != null) {
			policeVerifiedOn = r.policeVerifiedOn();
		}
	}

	/** KYC: the tenant's own details from the resident app (kind, status and lease stay with the admin). */
	void applyResidentProfile(OccupantService.ResidentProfile p) {
		name = p.name().trim();
		phone = blank(p.phone());
		email = blank(p.email());
		permanentAddress = blank(p.permanentAddress());
		occupation = blank(p.occupation());
		membersCount = p.membersCount() == null ? membersCount : p.membersCount();
		emergencyContact = blank(p.emergencyName()) == null ? null
				: Map.of("name", p.emergencyName().trim(), "phone", p.emergencyPhone() == null ? "" : p.emergencyPhone());
		dateOfBirth = p.dateOfBirth();
		gender = blank(p.gender());
		policeStation = blank(p.policeStation());
		policeVerificationRef = blank(p.policeVerificationRef());
		if (policeVerificationRef != null && "NOT_STARTED".equals(policeVerificationStatus)) {
			policeVerificationStatus = "APPLIED"; // the tenant has applied; the owner marks it verified
		}
		profileSubmittedAt = Instant.now();
	}

	/**
	 * ADR-036: the tenant changed their details or a KYC document. Complete → waiting for the owner again (also after
	 * an approval). Incomplete → not submitted, except a rejection stays so its reason remains visible until fixed.
	 */
	void kycChanged(boolean complete) {
		if (complete) {
			if (!"SUBMITTED".equals(kycStatus)) {
				kycStatus = "SUBMITTED";
				kycRejectReason = null;
			}
		} else if (!"REJECTED".equals(kycStatus)) {
			kycStatus = "NOT_SUBMITTED";
		}
	}

	/** ADR-036: the owner's one decision; only a submitted KYC can be decided, a rejection needs a reason. */
	void reviewKyc(boolean approve, String reason, UUID by) {
		if (!"SUBMITTED".equals(kycStatus)) {
			throw new com.flatapp.common.ApiException(org.springframework.http.HttpStatus.CONFLICT, "KYC_NOT_SUBMITTED",
					"This KYC is not waiting for review");
		}
		if (!approve && blank(reason) == null) {
			throw new com.flatapp.common.ApiException(org.springframework.http.HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
					"Say what the tenant must fix", "reason");
		}
		kycStatus = approve ? "APPROVED" : "REJECTED";
		kycRejectReason = approve ? null : reason.trim();
		kycReviewedAt = Instant.now();
		kycReviewedBy = by;
	}

	static String blank(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}

}
