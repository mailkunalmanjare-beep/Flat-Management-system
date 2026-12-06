package com.flatapp.occupant;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

/** Table {@code leases} (migration 0002b), P1-OCC-02/03. */
@Entity
@Table(name = "leases")
class Lease {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "flat_id", nullable = false, updatable = false)
	UUID flatId;

	@Column(name = "occupant_id", nullable = false, updatable = false)
	UUID occupantId;

	@Column(name = "start_date", nullable = false)
	LocalDate startDate;

	@Column(name = "end_date")
	LocalDate endDate;

	@Column(name = "monthly_rent", nullable = false, precision = 12, scale = 2)
	BigDecimal monthlyRent;

	@Column(name = "deposit_amount", nullable = false, precision = 12, scale = 2)
	BigDecimal depositAmount;

	/** Payment day of month (1–28) and grace days; filled from Settings → Billing rules when not given. */
	@Column(name = "due_day", nullable = false)
	int dueDay;

	@Column(name = "grace_days", nullable = false)
	int graceDays;

	@Column(name = "rent_increase_pct", nullable = false, precision = 5, scale = 2)
	BigDecimal rentIncreasePct;

	@Column(nullable = false)
	String status = "ACTIVE";

	@Column(name = "ended_on")
	LocalDate endedOn;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	@Version
	int version;

	protected Lease() {
	}

	Lease(UUID orgId, UUID flatId, UUID occupantId, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.flatId = flatId;
		this.occupantId = occupantId;
		this.createdBy = createdBy;
	}

	OccupantService.LeaseInfo info() {
		return new OccupantService.LeaseInfo(id, flatId, occupantId, startDate, endDate, endedOn, monthlyRent, depositAmount,
				status, dueDay, graceDays);
	}

}
