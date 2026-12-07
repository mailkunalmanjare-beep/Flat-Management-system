package com.flatapp.notice;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/** Table {@code notices} (migration 0002c), P1-NOT-01. Targets are in {@code notice_targets}. */
@Entity
@Table(name = "notices")
class Notice {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(nullable = false)
	String title;

	@Column(nullable = false)
	String body;

	@Column(nullable = false)
	String audience;

	@Column(nullable = false)
	String category = "GENERAL";

	@Column(name = "property_id")
	UUID propertyId;

	@JdbcTypeCode(SqlTypes.ARRAY)
	@Column(nullable = false)
	String[] channels;

	@Column(name = "published_at")
	Instant publishedAt;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	protected Notice() {
	}

	Notice(UUID orgId, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.createdBy = createdBy;
	}

}
