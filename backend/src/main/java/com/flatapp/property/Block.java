package com.flatapp.property;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code blocks} (migration 0002a): optional wings of a property (P1-PROP-03). */
@Entity
@Table(name = "blocks")
class Block {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "property_id", nullable = false, updatable = false)
	UUID propertyId;

	@Column(nullable = false)
	String name;

	@Column(name = "deleted_at")
	Instant deletedAt;

	protected Block() {
	}

	Block(UUID orgId, UUID propertyId, String name) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.propertyId = propertyId;
		this.name = name.trim();
	}

}
