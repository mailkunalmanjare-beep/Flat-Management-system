package com.flatapp.police;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.file.FileService;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * ADR-043 / P2-RNT-10, P1-ADM-12, P1-OPS-10. The main tenant applies; the owner only watches; the operator submits
 * it on the state police portal by hand and then approves with the certificate or rejects with a reason. A rejected
 * application is fixed and resubmitted (same row); approved ones are history.
 */
@Service
public class PoliceVerificationService {

	public record Application(UUID id, UUID flatId, UUID occupantId, String status, JsonNode details, String photoKey,
			String idDocKey, String rejectReason, String certificateKey, Instant submittedAt, Instant reviewedAt,
			Instant certificateUploadedAt) {
	}

	/** What the form starts with: KYC name / phone / birth date and the flat's address as the present address. */
	public record Prefill(String name, String phone, String dateOfBirth, String gender, String flat, String address,
			String city, String state, String pincode) {
	}

	public record ResidentView(Application application, Prefill prefill) {
	}

	public record OpsRow(UUID id, UUID orgId, String orgName, String flat, String residentName, String phone, String status,
			Instant submittedAt, Instant reviewedAt) {
	}

	public record Owner(String name, String phone, String email) {
	}

	public record OpsDetail(Application application, String orgName, String flat, String propertyAddress, String residentName,
			String residentPhone, List<Owner> owners) {
	}

	private static final String COLS = """
			id, flat_id, occupant_id, status, details::text, photo_key, id_doc_key, reject_reason, certificate_key,
			submitted_at, reviewed_at, certificate_uploaded_at""";

	private static final String FLAT = "concat_ws(' · ', p.name, b.name, f.number)";

	private final JdbcClient db;
	private final FileService files;
	private final JsonMapper json;

	PoliceVerificationService(JdbcClient db, FileService files, JsonMapper json) {
		this.db = db;
		this.files = files;
		this.json = json;
	}

	// --- resident ---------------------------------------------------------------------------------------

	/** The main tenant of the flat (PRIMARY link); family members and other flats get 403 / 404. */
	private UUID primaryOccupant(Tenant t, UUID flatId) {
		String relation = db.sql("select relation from user_flats where user_id = ? and flat_id = ? and org_id = ?")
			.params(t.userId(), flatId, t.orgId()).query(String.class).optional().orElseThrow(() -> ApiException.notFound("Flat"));
		if (!"PRIMARY".equals(relation)) {
			throw new ApiException(HttpStatus.FORBIDDEN, "MAIN_TENANT_ONLY", "Only the main tenant of the flat can apply for police verification");
		}
		return db.sql("select occupant_id from user_flats where user_id = ? and flat_id = ?").params(t.userId(), flatId)
			.query(UUID.class).single();
	}

	@Transactional(readOnly = true)
	public ResidentView forResident(Tenant t, UUID flatId) {
		UUID occupant = primaryOccupant(t, flatId);
		var app = db.sql("select " + COLS + " from police_verifications where occupant_id = ? and org_id = ? order by submitted_at desc limit 1")
			.params(occupant, t.orgId()).query(this::application).optional().orElse(null);
		var prefill = db.sql("""
				select o.name, o.phone, o.date_of_birth::text, o.gender, %s, p.address, p.city, p.state, p.pincode
				  from occupants o join flats f on f.id = o.flat_id join properties p on p.id = f.property_id
				  left join blocks b on b.id = f.block_id
				 where o.id = ? and o.org_id = ?""".formatted(FLAT))
			.params(occupant, t.orgId())
			.query((rs, n) -> new Prefill(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
					rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9)))
			.single();
		return new ResidentView(app, prefill);
	}

	/** New application, or the fixed version of a rejected one. One waiting at a time. */
	@Transactional
	public UUID submit(Tenant t, UUID flatId, PoliceForm.Details details, String photoKey, String idDocKey) {
		UUID occupant = primaryOccupant(t, flatId);
		requireKey(t, photoKey, "photoKey");
		requireKey(t, idDocKey, "idDocKey");
		var prev = details.previous();
		if (prev != null && prev.from() != null && prev.to() != null && prev.to().isBefore(prev.from())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "The leaving date must be after the date of occupancy", "previous.to");
		}
		String body = json.writeValueAsString(details);
		record Open(UUID id, String status) {
		}
		var open = db.sql("select id, status from police_verifications where occupant_id = ? and status <> 'APPROVED' for update")
			.param(occupant).query((rs, n) -> new Open(rs.getObject(1, UUID.class), rs.getString(2))).optional();
		if (open.isPresent() && "SUBMITTED".equals(open.get().status())) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_SUBMITTED", "Your application is already with the verification team");
		}
		if (open.isPresent()) {
			db.sql("""
					update police_verifications set status = 'SUBMITTED', details = cast(? as jsonb), photo_key = ?, id_doc_key = ?,
					       reject_reason = null, reviewed_by = null, reviewed_at = null, submitted_by = ?, submitted_at = now()
					 where id = ?""")
				.params(body, photoKey, idDocKey, t.userId(), open.get().id()).update();
			return open.get().id();
		}
		return db.sql("""
				insert into police_verifications (org_id, flat_id, occupant_id, details, photo_key, id_doc_key, submitted_by)
				values (?, ?, ?, cast(? as jsonb), ?, ?, ?) returning id""")
			.params(t.orgId(), flatId, occupant, body, photoKey, idDocKey, t.userId()).query(UUID.class).single();
	}

	private static void requireKey(Tenant t, String key, String field) {
		if (key == null || !key.startsWith("police/") || !FileService.belongsTo(t.orgId(), key)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
					"photoKey".equals(field) ? "Upload the tenant's photo" : "Upload a scan of the identity document", field);
		}
	}

	// --- owner ------------------------------------------------------------------------------------------

	/** The owner downloaded the certificate: their "new certificate" badge clears. */
	@Transactional
	public void seen(Tenant admin, UUID id) {
		if (db.sql("update police_verifications set owner_seen_at = coalesce(owner_seen_at, now()) where id = ? and org_id = ?")
			.params(id, admin.orgId()).update() == 0) {
			throw ApiException.notFound("Police verification");
		}
	}

	// --- operator (Super Admin) -------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public List<OpsRow> list(String status) {
		return db.sql("""
				select v.id, v.org_id, g.name, %s, o.name, o.phone, v.status, v.submitted_at, v.reviewed_at
				  from police_verifications v join organizations g on g.id = v.org_id join occupants o on o.id = v.occupant_id
				  join flats f on f.id = v.flat_id join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id
				 where (cast(? as text) is null or v.status = ?)
				 order by (v.status = 'SUBMITTED') desc, v.submitted_at desc limit 300""".formatted(FLAT))
			.params(status, status)
			.query((rs, n) -> new OpsRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
					rs.getString(5), rs.getString(6), rs.getString(7), ts(rs.getTimestamp(8)), ts(rs.getTimestamp(9))))
			.list();
	}

	@Transactional(readOnly = true)
	public long waiting() {
		return db.sql("select count(*) from police_verifications where status = 'SUBMITTED'").query(Long.class).single();
	}

	@Transactional(readOnly = true)
	public OpsDetail detail(UUID id) {
		UUID org = orgOf(id);
		var app = db.sql("select " + COLS + " from police_verifications where id = ?").param(id).query(this::application).single();
		record Head(String org, String flat, String address, String name, String phone) {
		}
		var h = db.sql("""
				select g.name, %s, concat_ws(', ', p.address, p.city, p.state, p.pincode), o.name, o.phone
				  from police_verifications v join organizations g on g.id = v.org_id join occupants o on o.id = v.occupant_id
				  join flats f on f.id = v.flat_id join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id
				 where v.id = ?""".formatted(FLAT))
			.param(id).query((rs, n) -> new Head(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5))).single();
		var owners = db.sql("select name, phone, email from users where org_id = ? and role = 'OWNER_ADMIN' and deleted_at is null")
			.param(org).query((rs, n) -> new Owner(rs.getString(1), rs.getString(2), rs.getString(3))).list();
		return new OpsDetail(app, h.org(), h.flat(), h.address(), h.name(), h.phone(), owners);
	}

	/** Signed download for this application's photo, ID scan or certificate only. */
	@Transactional(readOnly = true)
	public String fileUrl(UUID id, String key) {
		UUID org = orgOf(id);
		int mine = db.sql("select count(*) from police_verifications where id = ? and ? in (photo_key, id_doc_key, certificate_key)")
			.params(id, key).query(Integer.class).single();
		if (mine == 0) {
			throw ApiException.notFound("File");
		}
		return files.downloadUrl(org, key);
	}

	/** Upload slot for the certificate, inside the tenant's organization. */
	public FileService.UploadUrl certificateUploadUrl(UUID id, String contentType, long size) {
		return files.uploadUrl(orgOf(id), "police", contentType, size);
	}

	@Transactional
	public void approve(UUID operator, UUID id, String certificateKey) {
		UUID org = orgOf(id);
		if (certificateKey == null || !certificateKey.startsWith("police/") || !FileService.belongsTo(org, certificateKey)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload the police certificate", "certificateKey");
		}
		decide(operator, id, """
				update police_verifications set status = 'APPROVED', certificate_key = ?, certificate_uploaded_at = now(),
				       owner_seen_at = null, reviewed_by = ?, reviewed_at = now() where id = ? and status = 'SUBMITTED'""",
				new Object[] { certificateKey, operator, id }, "APPROVE", null,
				"Police verification approved", "Your police verification certificate is ready. Open Police verification to download it.");
	}

	@Transactional
	public void reject(UUID operator, UUID id, String reason) {
		decide(operator, id, """
				update police_verifications set status = 'REJECTED', reject_reason = ?, reviewed_by = ?, reviewed_at = now()
				 where id = ? and status = 'SUBMITTED'""",
				new Object[] { reason, operator, id }, "REJECT", reason,
				"Police verification needs changes: " + reason, "Open Police verification, fix it and submit again.");
	}

	private void decide(UUID operator, UUID id, String sql, Object[] params, String op, String reason, String title, String body) {
		UUID org = orgOf(id);
		if (db.sql(sql).params(params).update() == 0) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_WAITING", "This application is not waiting for a decision");
		}
		// the tenant who submitted it gets a notification (same as KYC decisions)
		db.sql("""
				insert into notifications (org_id, user_id, type, title, body, data)
				select org_id, submitted_by, 'DOCUMENT', ?, ?, cast(? as jsonb) from police_verifications where id = ?""")
			.params(title, body, json.writeValueAsString(Map.of("police_verification_id", id.toString())), id).update();
		db.sql("insert into audit_logs (org_id, user_id, entity, entity_id, action, after) values (?, ?, 'police_verifications', ?, 'UPDATE', cast(? as jsonb))")
			.params(org, operator, id, json.writeValueAsString(reason == null ? Map.of("op", op) : Map.of("op", op, "reason", reason))).update();
	}

	private UUID orgOf(UUID id) {
		return db.sql("select org_id from police_verifications where id = ?").param(id).query(UUID.class).optional()
			.orElseThrow(() -> ApiException.notFound("Police verification"));
	}

	private Application application(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
		return new Application(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getObject(3, UUID.class), rs.getString(4),
				json.readTree(rs.getString(5)), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
				ts(rs.getTimestamp(10)), ts(rs.getTimestamp(11)), ts(rs.getTimestamp(12)));
	}

	private static Instant ts(java.sql.Timestamp t) {
		return t == null ? null : t.toInstant();
	}

}
