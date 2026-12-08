package com.flatapp.occupant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.common.ApiException;

/** ADR-036: the KYC status machine. */
class KycStatusTests {

	@Test
	void completeProfileWaitsForTheOwner() {
		Occupant o = new Occupant();
		o.kycChanged(false);
		assertThat(o.kycStatus).isEqualTo("NOT_SUBMITTED");
		o.kycChanged(true);
		assertThat(o.kycStatus).isEqualTo("SUBMITTED");
	}

	@Test
	void ownerApprovesOrRejectsWithAReason() {
		Occupant o = new Occupant();
		o.kycChanged(true);
		assertThatThrownBy(() -> o.reviewKyc(false, " ", UUID.randomUUID()))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("REASON_REQUIRED"));
		o.reviewKyc(false, "PAN photo blurry", UUID.randomUUID());
		assertThat(o.kycStatus).isEqualTo("REJECTED");
		assertThat(o.kycRejectReason).isEqualTo("PAN photo blurry");

		// still incomplete while fixing: the reason stays visible
		o.kycChanged(false);
		assertThat(o.kycStatus).isEqualTo("REJECTED");
		// fixed: back to the owner, reason cleared
		o.kycChanged(true);
		assertThat(o.kycStatus).isEqualTo("SUBMITTED");
		assertThat(o.kycRejectReason).isNull();

		o.reviewKyc(true, null, UUID.randomUUID());
		assertThat(o.kycStatus).isEqualTo("APPROVED");
		assertThat(o.kycReviewedAt).isNotNull();
	}

	@Test
	void aChangeAfterApprovalNeedsApprovalAgain() {
		Occupant o = new Occupant();
		o.kycChanged(true);
		o.reviewKyc(true, null, UUID.randomUUID());
		o.kycChanged(true);
		assertThat(o.kycStatus).isEqualTo("SUBMITTED");
		assertThatThrownBy(() -> new Occupant().reviewKyc(true, null, UUID.randomUUID()))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("KYC_NOT_SUBMITTED"));
	}

}
