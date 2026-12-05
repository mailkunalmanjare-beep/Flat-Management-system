package com.flatapp.occupant;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code occupant_documents} (migration 0002b), P1-OCC-04. The file itself is in Supabase Storage. */
@Entity
@Table(name = "occupant_documents")
class OccupantDocument {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "occupant_id", nullable = false, updatable = false)
	UUID occupantId;

	@Column(name = "doc_type", nullable = false)
	String docType;

	@Column(name = "file_key", nullable = false)
	String fileKey;

	@Column(name = "file_name")
	String fileName;

	@Column(nullable = false)
	String status;

	@Column(name = "id_last4")
	String idLast4;

	@Column(name = "uploaded_by", updatable = false)
	UUID uploadedBy;

	@Column(name = "deleted_at")
	Instant deletedAt;

	protected OccupantDocument() {
	}

	OccupantDocument(UUID orgId, UUID occupantId, String docType, String fileKey, String fileName, UUID uploadedBy, String status) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.occupantId = occupantId;
		this.docType = docType;
		this.fileKey = fileKey;
		this.fileName = fileName;
		this.uploadedBy = uploadedBy;
		this.status = status;
	}

}
