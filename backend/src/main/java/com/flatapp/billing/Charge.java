package com.flatapp.billing;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code flat_charges} (migration 0003), P1-BILL-01. */
@Entity
@Table(name = "flat_charges")
class Charge {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "flat_id", nullable = false, updatable = false)
	UUID flatId;

	@Column(name = "charge_type", nullable = false)
	String chargeType;

	@Column(nullable = false)
	String calc;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal rate;

	String label;

	@Column(name = "active_from", nullable = false)
	LocalDate activeFrom;

	@Column(name = "active_to")
	LocalDate activeTo;

	@Column(name = "deleted_at")
	Instant deletedAt;

	protected Charge() {
	}

	Charge(UUID orgId, UUID flatId) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.flatId = flatId;
	}

	InvoiceCalculator.ChargeRule rule() {
		return new InvoiceCalculator.ChargeRule(chargeType, calc, rate, label, activeFrom, activeTo);
	}

}
