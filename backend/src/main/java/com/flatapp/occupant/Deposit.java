package com.flatapp.occupant;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/** Table {@code deposits} (migration 0002b), P1-OCC-05: one per lease. */
@Entity
@Table(name = "deposits")
class Deposit {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "lease_id", nullable = false, updatable = false)
	UUID leaseId;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal amount;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal received = BigDecimal.ZERO;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal refunded = BigDecimal.ZERO;

	@JdbcTypeCode(SqlTypes.JSON)
	@Column(nullable = false)
	List<OccupantService.Deduction> deductions = new ArrayList<>();

	/** PENDING until money is received, HELD while held, SETTLED after move-out. */
	@Column(nullable = false)
	String status = "PENDING";

	@Version
	int version;

	protected Deposit() {
	}

	Deposit(UUID orgId, UUID leaseId, BigDecimal amount) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.leaseId = leaseId;
		this.amount = amount;
	}

	OccupantService.DepositInfo info() {
		return new OccupantService.DepositInfo(id, leaseId, amount, received, refunded, List.copyOf(deductions), status);
	}

}
