package com.flatapp.property;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

/** Table {@code flats} (migration 0002a), P1-PROP-04/05. */
@Entity
@Table(name = "flats")
class Flat {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "property_id", nullable = false, updatable = false)
	UUID propertyId;

	@Column(name = "block_id")
	UUID blockId;

	@Column(nullable = false)
	String number;

	Integer floor;

	@Column(nullable = false)
	String type;

	@Column(name = "area_sqft", precision = 10, scale = 2)
	BigDecimal areaSqft;

	/** VACANT / MAINTENANCE set by the admin; OCCUPIED only by an active lease (P1-PROP-05). */
	@Column(nullable = false)
	String status;

	@Column(name = "reminders_enabled", nullable = false)
	boolean remindersEnabled = true;

	/** P1-NOT-04: this flat's own reminder days; null = the organization's. */
	@org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.ARRAY)
	@Column(name = "reminder_offsets", columnDefinition = "int[]")
	Integer[] reminderOffsets;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	/** Boxed: null marks a new row, so saving one does not select it first (ids are assigned here). */
	@Version
	Integer version;

	protected Flat() {
	}

	Flat(UUID orgId, UUID propertyId, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.propertyId = propertyId;
		this.createdBy = createdBy;
		this.status = "VACANT";
	}

}
