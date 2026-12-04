package com.flatapp.property;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

/** Table {@code properties} (migration 0002a). */
@Entity
@Table(name = "properties")
class Property {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(nullable = false)
	String name;

	String address;

	String city;

	String state;

	String pincode;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	@Version
	int version;

	protected Property() {
	}

	Property(UUID orgId, UUID createdBy, PropertyController.PropertyRequest req) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.createdBy = createdBy;
		update(req);
	}

	void update(PropertyController.PropertyRequest req) {
		this.name = req.name().trim();
		this.address = blankToNull(req.address());
		this.city = blankToNull(req.city());
		this.state = blankToNull(req.state());
		this.pincode = blankToNull(req.pincode());
	}

	static String blankToNull(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}

}
