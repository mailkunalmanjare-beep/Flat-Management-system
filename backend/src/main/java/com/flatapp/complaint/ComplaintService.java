package com.flatapp.complaint;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.property.PropertyService;

/**
 * Complaints (P1-CMP-01..04). Notes are rows in {@code complaint_comments} with {@code internal = true};
 * the Phase 2 resident chat writes to the same table with {@code internal = false} (one thread, two apps).
 */
@Service
public class ComplaintService {

	/** P1-CMP-02 status flow; RESOLVED can be REOPENED. */
	static final Map<String, Set<String>> FLOW = Map.of(
			"OPEN", Set.of("IN_PROGRESS", "RESOLVED", "CLOSED"),
			"IN_PROGRESS", Set.of("RESOLVED"),
			"RESOLVED", Set.of("CLOSED", "REOPENED"),
			"REOPENED", Set.of("IN_PROGRESS", "RESOLVED"),
			"CLOSED", Set.of());

	public record ComplaintInfo(UUID id, UUID flatId, UUID raisedBy, String title, String status) {
	}

	private final ComplaintRepository complaints;
	private final CommentRepository comments;
	private final AttachmentRepository attachments;
	private final PropertyService properties;

	ComplaintService(ComplaintRepository complaints, CommentRepository comments, AttachmentRepository attachments,
			PropertyService properties) {
		this.complaints = complaints;
		this.comments = comments;
		this.attachments = attachments;
		this.properties = properties;
	}

	/** P1-CMP-01 (admin) and P2-RCM-01 (resident, flat checked by the caller). */
	@Transactional
	public UUID create(Tenant t, ComplaintController.ComplaintRequest r) {
		UUID propertyId = r.propertyId();
		if (r.flatId() != null) {
			var flat = properties.flatInfo(t.orgId(), r.flatId());
			propertyId = flat.propertyId();
		}
		else if (propertyId == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose a flat or a property", "propertyId");
		}
		else {
			properties.requireProperty(t.orgId(), propertyId);
		}
		Complaint c = new Complaint(t.orgId(), propertyId, r.flatId(), t.userId());
		c.category = r.category();
		c.priority = r.priority() == null ? "MEDIUM" : r.priority();
		c.title = r.title().trim();
		c.description = r.description() == null || r.description().isBlank() ? null : r.description().trim();
		c.preferredVisit = r.preferredVisit();
		complaints.saveAndFlush(c);
		addFiles(t, c.id, r.photoKeys());
		return c.id;
	}

	/** P2-RCM-01: a resident raises a complaint for their flat (the caller has checked the flat is theirs). */
	@Transactional
	public UUID createForResident(Tenant t, UUID flatId, String category, String title, String description,
			String preferredVisit, List<String> photoKeys) {
		return create(t, new ComplaintController.ComplaintRequest(flatId, null, category, null, title, description, preferredVisit, photoKeys));
	}

	/** P1-CMP-02/03: status change with an optional note; resolution date recorded. */
	@Transactional
	public void changeStatus(Tenant t, UUID id, String status, String note) {
		Complaint c = find(t.orgId(), id);
		if (!FLOW.get(c.status).contains(status)) {
			throw new ApiException(HttpStatus.CONFLICT, "INVALID_STATUS_CHANGE",
					"A complaint that is " + c.status.replace('_', ' ').toLowerCase() + " cannot move to " + status.replace('_', ' ').toLowerCase());
		}
		c.status = status;
		c.resolvedAt = "RESOLVED".equals(status) ? Instant.now() : "REOPENED".equals(status) ? null : c.resolvedAt;
		comments.save(new Comment(t.orgId(), id, t.userId(), note == null || note.isBlank() ? "Status: " + status : note.trim(), true, status));
	}

	@Transactional
	public void update(Tenant t, UUID id, String priority, String category) {
		Complaint c = find(t.orgId(), id);
		c.priority = priority;
		c.category = category;
	}

	/** P1-CMP-03 note (internal) or P2 chat message (internal = false, seen by the resident). */
	@Transactional
	public UUID comment(Tenant t, UUID complaintId, String body, boolean internal, List<String> fileKeys) {
		find(t.orgId(), complaintId);
		Comment c = new Comment(t.orgId(), complaintId, t.userId(), body.trim(), internal, null);
		c.fileKeys = checkKeys(t, fileKeys).toArray(String[]::new);
		return comments.save(c).id;
	}

	@Transactional
	public void addFiles(Tenant t, UUID complaintId, List<String> keys) {
		for (String k : checkKeys(t, keys)) {
			attachments.save(new Attachment(t.orgId(), complaintId, k));
		}
	}

	@Transactional(readOnly = true)
	public ComplaintInfo info(UUID orgId, UUID id) {
		Complaint c = find(orgId, id);
		return new ComplaintInfo(c.id, c.flatId, c.raisedBy, c.title, c.status);
	}

	/** P2-RCM-03: the resident rates a resolved complaint (stored as a note) or reopens it. */
	@Transactional
	public void residentClose(Tenant t, UUID id, boolean fixed, Integer rating, String feedback) {
		Complaint c = find(t.orgId(), id);
		if (!"RESOLVED".equals(c.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_RESOLVED", "You can rate a complaint once it is resolved");
		}
		String next = fixed ? "CLOSED" : "REOPENED";
		c.status = next;
		if (fixed) {
			c.rating = rating;
			c.feedback = feedback == null || feedback.isBlank() ? null : feedback.trim();
		}
		if (!fixed) {
			c.resolvedAt = null;
		}
		String text = fixed ? "Rated " + rating + "/5" + (feedback == null || feedback.isBlank() ? "" : ": " + feedback.trim())
				: "Not fixed" + (feedback == null || feedback.isBlank() ? "" : ": " + feedback.trim());
		comments.save(new Comment(t.orgId(), id, t.userId(), text, false, next));
	}

	private List<String> checkKeys(Tenant t, List<String> keys) {
		if (keys == null) {
			return List.of();
		}
		if (keys.size() > 5) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "TOO_MANY_PHOTOS", "Add at most 5 photos", "photoKeys");
		}
		for (String k : keys) {
			if (!k.startsWith("complaints/" + t.orgId() + "/")) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILE_KEY", "Upload the photo again", "photoKeys");
			}
		}
		return keys;
	}

	private Complaint find(UUID orgId, UUID id) {
		return complaints.findLive(id, orgId).orElseThrow(() -> ApiException.notFound("Complaint"));
	}

}

@Entity
@Table(name = "complaints")
class Complaint {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "property_id", nullable = false)
	UUID propertyId;

	@Column(name = "flat_id")
	UUID flatId;

	@Column(name = "raised_by", updatable = false)
	UUID raisedBy;

	@Column(nullable = false)
	String category;

	@Column(nullable = false)
	String priority;

	@Column(nullable = false)
	String title;

	String description;

	@Column(nullable = false)
	String status = "OPEN";

	@Column(name = "preferred_visit")
	String preferredVisit;

	@Column(name = "resolved_at")
	Instant resolvedAt;

	Integer rating;

	String feedback;

	@Column(name = "deleted_at")
	Instant deletedAt;

	@Version
	int version;

	protected Complaint() {
	}

	Complaint(UUID orgId, UUID propertyId, UUID flatId, UUID raisedBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.propertyId = propertyId;
		this.flatId = flatId;
		this.raisedBy = raisedBy;
	}

}

@Entity
@Table(name = "complaint_comments")
class Comment {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "complaint_id", nullable = false, updatable = false)
	UUID complaintId;

	@Column(name = "author_id", updatable = false)
	UUID authorId;

	@Column(nullable = false, updatable = false)
	String body;

	@Column(nullable = false, updatable = false)
	boolean internal;

	@Column(name = "status_change", updatable = false)
	String statusChange;

	@JdbcTypeCode(SqlTypes.ARRAY)
	@Column(name = "file_keys", nullable = false)
	String[] fileKeys = {};

	protected Comment() {
	}

	Comment(UUID orgId, UUID complaintId, UUID authorId, String body, boolean internal, String statusChange) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.complaintId = complaintId;
		this.authorId = authorId;
		this.body = body;
		this.internal = internal;
		this.statusChange = statusChange;
	}

}

@Entity
@Table(name = "complaint_attachments")
class Attachment {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "complaint_id", nullable = false, updatable = false)
	UUID complaintId;

	@Column(name = "file_key", nullable = false, updatable = false)
	String fileKey;

	protected Attachment() {
	}

	Attachment(UUID orgId, UUID complaintId, String fileKey) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.complaintId = complaintId;
		this.fileKey = fileKey;
	}

}

interface ComplaintRepository extends JpaRepository<Complaint, UUID> {

	@Query("select c from Complaint c where c.id = :id and c.orgId = :orgId and c.deletedAt is null")
	Optional<Complaint> findLive(UUID id, UUID orgId);

}

interface CommentRepository extends JpaRepository<Comment, UUID> {
}

interface AttachmentRepository extends JpaRepository<Attachment, UUID> {
}
