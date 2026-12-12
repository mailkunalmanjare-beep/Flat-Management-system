package com.flatapp.agreement;

import java.time.Instant;
import java.util.ArrayList;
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
import tools.jackson.databind.node.ObjectNode;

/**
 * ADR-044 / P1-ADM-13, P2-RNT-11, P1-OPS-11. The owner sends a request for a flat (their saved details + terms are
 * copied into it), the main tenant adds their part, the operator registers it on the state portal by hand and uploads
 * the registered agreement, or rejects it naming who must fix it. Residents never see the owner's document keys.
 */
@Service
public class RentAgreementService {

	public record Agreement(UUID id, UUID flatId, UUID leaseId, UUID occupantId, String status, JsonNode ownerPart, JsonNode tenantPart,
			String rejectReason, String fixBy, String agreementKey, Instant sentAt, Instant submittedAt, Instant registeredAt) {
	}

	public record Lease(UUID id, String startDate, String endDate, java.math.BigDecimal rent, java.math.BigDecimal deposit) {
	}

	public record Person(String name, String phone, String email) {
	}

	/** Everything the owner's Apply page starts with. {@code profile} / {@code propertyDocs}: null until saved. */
	public record Prefill(String flat, UUID propertyId, String propertyAddress, java.math.BigDecimal areaSqft, Lease lease, Person tenant,
			Person ownerLogin, JsonNode profile, JsonNode propertyDocs, Agreement open) {
	}

	public record TenantPrefill(String name, String phone, String email, String dateOfBirth, String occupation, String permanentAddress) {
	}

	public record ResidentView(Agreement agreement, String flat, String propertyAddress, TenantPrefill prefill) {
	}

	public record OpsRow(UUID id, String orgName, String flat, String ownerName, String tenantName, String status, Instant sentAt,
			Instant submittedAt) {
	}

	public record OpsDetail(Agreement agreement, String orgName, String flat, String propertyAddress, java.math.BigDecimal areaSqft,
			String tenantName, String tenantPhone, List<Person> owners) {
	}

	private static final String COLS = """
			a.id, a.flat_id, a.lease_id, a.occupant_id, a.status, a.owner_part::text, a.tenant_part::text, a.reject_reason, a.fix_by,
			a.agreement_key, a.sent_at, a.submitted_at, a.registered_at""";

	private static final String FLAT = "concat_ws(' · ', p.name, b.name, f.number)";

	private static final String ADDRESS = "concat_ws(', ', p.address, p.city, p.state, p.pincode)";

	private final JdbcClient db;
	private final FileService files;
	private final JsonMapper json;

	RentAgreementService(JdbcClient db, FileService files, JsonMapper json) {
		this.db = db;
		this.files = files;
		this.json = json;
	}

	// --- owner: saved details ---------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public JsonNode profile(Tenant admin) {
		return db.sql("select jsonb_build_object('owner', owner, 'witness', witness, 'propertyDocs', property_docs)::text from agreement_profiles where org_id = ?")
			.param(admin.orgId()).query(String.class).optional().map(json::readTree).orElse(null);
	}

	@Transactional
	public void saveProfile(Tenant admin, AgreementForm.Profile p) {
		if (p.owner().email() == null || p.owner().email().isBlank()) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Enter the owner's email", "owner.email");
		}
		requireKeys(admin.orgId(), "owner", p.owner().aadhaarKey(), p.owner().panKey(), p.owner().photoKey());
		requireWitnessKeys(admin.orgId(), "witness", p.witness());
		db.sql("""
				insert into agreement_profiles (org_id, owner, witness) values (?, cast(? as jsonb), cast(? as jsonb))
				on conflict (org_id) do update set owner = excluded.owner, witness = excluded.witness""")
			.params(admin.orgId(), json.writeValueAsString(p.owner()), json.writeValueAsString(p.witness())).update();
	}

	@Transactional
	public void savePropertyDocs(Tenant admin, UUID propertyId, AgreementForm.PropertyDocs d) {
		if (db.sql("select count(*) from properties where id = ? and org_id = ? and deleted_at is null").params(propertyId, admin.orgId())
			.query(Integer.class).single() == 0) {
			throw ApiException.notFound("Property");
		}
		requireKeys(admin.orgId(), "", d.ownershipKey(), d.electricityKey());
		String one = json.writeValueAsString(Map.of(propertyId.toString(), d));
		db.sql("""
				insert into agreement_profiles (org_id, property_docs) values (?, cast(? as jsonb))
				on conflict (org_id) do update set property_docs = agreement_profiles.property_docs || excluded.property_docs""")
			.params(admin.orgId(), one).update();
	}

	// --- owner: requests --------------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public Prefill prefill(Tenant admin, UUID flatId) {
		record Head(String flat, UUID property, String address, java.math.BigDecimal area) {
		}
		var h = db.sql("""
				select %s, p.id, %s, f.area_sqft from flats f join properties p on p.id = f.property_id
				  left join blocks b on b.id = f.block_id where f.id = ? and f.org_id = ? and f.deleted_at is null""".formatted(FLAT, ADDRESS))
			.params(flatId, admin.orgId())
			.query((rs, n) -> new Head(rs.getString(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getBigDecimal(4)))
			.optional().orElseThrow(() -> ApiException.notFound("Flat"));
		record L(Lease lease, Person tenant) {
		}
		var l = db.sql("""
				select l.id, l.start_date::text, l.end_date::text, l.monthly_rent, l.deposit_amount, o.name, o.phone, o.email
				  from leases l join occupants o on o.id = l.occupant_id
				 where l.flat_id = ? and l.org_id = ? and l.status = 'ACTIVE' and l.deleted_at is null""")
			.params(flatId, admin.orgId())
			.query((rs, n) -> new L(new Lease(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBigDecimal(4), rs.getBigDecimal(5)),
					new Person(rs.getString(6), rs.getString(7), rs.getString(8))))
			.optional()
			.orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "NO_ACTIVE_LEASE", "This flat has no active tenant. Add the tenant first."));
		var me = db.sql("select name, phone, email from users where id = ?").param(admin.userId())
			.query((rs, n) -> new Person(rs.getString(1), rs.getString(2), rs.getString(3))).optional().orElse(null);
		JsonNode profile = profile(admin);
		JsonNode docs = profile == null ? null : profile.path("propertyDocs").get(h.property().toString());
		var open = db.sql("select " + COLS + " from rent_agreements a where a.lease_id = ? and a.status not in ('REGISTERED', 'CANCELLED')")
			.param(l.lease().id()).query(this::agreement).optional().orElse(null);
		return new Prefill(h.flat(), h.property(), h.address(), h.area(), l.lease(), l.tenant(), me,
				profile == null || profile.path("owner").isNull() ? null : profile, docs, open);
	}

	/** Sends a new request for the flat's active lease: the saved owner details are copied into it. */
	@Transactional
	public UUID create(Tenant admin, UUID flatId, AgreementForm.Terms terms, AgreementForm.Witness witness) {
		checkTerms(terms);
		record L(UUID lease, UUID occupant, UUID property) {
		}
		var l = db.sql("""
				select l.id, l.occupant_id, f.property_id from leases l join flats f on f.id = l.flat_id
				 where l.flat_id = ? and l.org_id = ? and l.status = 'ACTIVE' and l.deleted_at is null for update of l""")
			.params(flatId, admin.orgId())
			.query((rs, n) -> new L(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getObject(3, UUID.class)))
			.optional()
			.orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "NO_ACTIVE_LEASE", "This flat has no active tenant. Add the tenant first."));
		if (db.sql("select count(*) from rent_agreements where lease_id = ? and status not in ('REGISTERED', 'CANCELLED')").param(l.lease())
			.query(Integer.class).single() > 0) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_OPEN", "A rent agreement for this tenant is already in progress");
		}
		String part = ownerPart(admin, l.property(), terms, witness);
		UUID id = db.sql("""
				insert into rent_agreements (org_id, flat_id, lease_id, occupant_id, owner_part, owner_seen_at, created_by)
				values (?, ?, ?, ?, cast(? as jsonb), now(), ?) returning id""")
			.params(admin.orgId(), flatId, l.lease(), l.occupant(), part, admin.userId()).query(UUID.class).single();
		notifyTenant(id, "Rent agreement: please add your details",
				"Your owner started the rent agreement. Open Rent agreement, add your details and documents, and submit.");
		return id;
	}

	/** Changes the terms (and re-copies the saved owner details) while waiting for the tenant, or after a rejection for the owner. */
	@Transactional
	public void update(Tenant admin, UUID id, AgreementForm.Terms terms, AgreementForm.Witness witness) {
		checkTerms(terms);
		var a = lock(id, admin.orgId());
		boolean fixing = "REJECTED".equals(a.status()) && "OWNER".equals(a.fixBy());
		if (!"WAITING_TENANT".equals(a.status()) && !fixing) {
			throw new ApiException(HttpStatus.CONFLICT, "LOCKED", "The tenant has submitted it; it can no longer be changed");
		}
		UUID property = db.sql("select property_id from flats where id = ?").param(a.flatId()).query(UUID.class).single();
		String part = ownerPart(admin, property, terms, witness);
		db.sql("""
				update rent_agreements set owner_part = cast(? as jsonb), owner_seen_at = now(),
				       status = case when ? then 'SUBMITTED' else status end,
				       submitted_at = case when ? then now() else submitted_at end,
				       reject_reason = case when ? then null else reject_reason end,
				       fix_by = case when ? then null else fix_by end
				 where id = ?""")
			.params(part, fixing, fixing, fixing, fixing, id).update();
	}

	@Transactional
	public void cancel(Tenant admin, UUID id) {
		var a = lock(id, admin.orgId());
		if (!"WAITING_TENANT".equals(a.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "LOCKED", "Only a request still waiting for the tenant can be cancelled");
		}
		db.sql("update rent_agreements set status = 'CANCELLED', owner_seen_at = now() where id = ?").param(id).update();
		notifyTenant(id, "Rent agreement cancelled", "Your owner cancelled the rent agreement request.");
	}

	@Transactional
	public void seen(Tenant admin, UUID id) {
		if (db.sql("update rent_agreements set owner_seen_at = coalesce(owner_seen_at, now()) where id = ? and org_id = ?")
			.params(id, admin.orgId()).update() == 0) {
			throw ApiException.notFound("Rent agreement");
		}
	}

	private String ownerPart(Tenant admin, UUID property, AgreementForm.Terms terms, AgreementForm.Witness witness) {
		JsonNode profile = profile(admin);
		if (profile == null || profile.path("owner").isNull() || profile.path("owner").isMissingNode()) {
			throw new ApiException(HttpStatus.CONFLICT, "OWNER_DETAILS_MISSING", "Fill in your owner details first");
		}
		JsonNode docs = profile.path("propertyDocs").get(property.toString());
		if (docs == null) {
			throw new ApiException(HttpStatus.CONFLICT, "PROPERTY_DOCS_MISSING", "Upload this property's ownership proof and electricity bill first");
		}
		if (witness != null) {
			requireWitnessKeys(admin.orgId(), "witness", witness);
		}
		ObjectNode part = json.createObjectNode();
		part.set("terms", json.valueToTree(terms));
		part.set("owner", profile.get("owner"));
		part.set("witness", witness != null ? json.valueToTree(witness) : profile.get("witness"));
		part.set("property", docs);
		return json.writeValueAsString(part);
	}

	private static void checkTerms(AgreementForm.Terms t) {
		if (!t.endDate().isAfter(t.startDate())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "The end date must be after the start date", "terms.endDate");
		}
	}

	// --- resident ---------------------------------------------------------------------------------------

	/** The main tenant of the flat (PRIMARY link); family members and other flats get 403 / 404. */
	private UUID primaryOccupant(Tenant t, UUID flatId) {
		String relation = db.sql("select relation from user_flats where user_id = ? and flat_id = ? and org_id = ?")
			.params(t.userId(), flatId, t.orgId()).query(String.class).optional().orElseThrow(() -> ApiException.notFound("Flat"));
		if (!"PRIMARY".equals(relation)) {
			throw new ApiException(HttpStatus.FORBIDDEN, "MAIN_TENANT_ONLY", "Only the main tenant of the flat can fill the rent agreement");
		}
		return db.sql("select occupant_id from user_flats where user_id = ? and flat_id = ?").params(t.userId(), flatId)
			.query(UUID.class).single();
	}

	@Transactional(readOnly = true)
	public ResidentView forResident(Tenant t, UUID flatId) {
		UUID occupant = primaryOccupant(t, flatId);
		var a = db.sql("select " + COLS + " from rent_agreements a where a.occupant_id = ? and a.org_id = ? and a.status <> 'CANCELLED' order by a.sent_at desc limit 1")
			.params(occupant, t.orgId()).query(this::agreement).optional().map(RentAgreementService::withoutOwnerFiles).orElse(null);
		record Head(String flat, String address, TenantPrefill p) {
		}
		var h = db.sql("""
				select %s, %s, o.name, o.phone, o.email, o.date_of_birth::text, o.occupation, o.permanent_address
				  from occupants o join flats f on f.id = o.flat_id join properties p on p.id = f.property_id
				  left join blocks b on b.id = f.block_id where o.id = ? and o.org_id = ?""".formatted(FLAT, ADDRESS))
			.params(occupant, t.orgId())
			.query((rs, n) -> new Head(rs.getString(1), rs.getString(2), new TenantPrefill(rs.getString(3), rs.getString(4), rs.getString(5),
					rs.getString(6), rs.getString(7), rs.getString(8))))
			.single();
		return new ResidentView(a, h.flat(), h.address(), h.p());
	}

	/** The tenant can read the owner's typed details, not their documents (ADR-044). */
	static Agreement withoutOwnerFiles(Agreement a) {
		ObjectNode part = ((ObjectNode) a.ownerPart()).deepCopy();
		part.remove("property");
		for (String who : List.of("owner", "witness")) {
			if (part.get(who) instanceof ObjectNode p) {
				p.properties().removeIf(e -> e.getKey().endsWith("Key"));
			}
		}
		return new Agreement(a.id(), a.flatId(), a.leaseId(), a.occupantId(), a.status(), part, a.tenantPart(), a.rejectReason(), a.fixBy(),
				a.agreementKey(), a.sentAt(), a.submittedAt(), a.registeredAt());
	}

	@Transactional
	public void submit(Tenant t, UUID id, AgreementForm.TenantPart part) {
		var a = db.sql("select " + COLS + " from rent_agreements a where a.id = ? and a.org_id = ? for update").params(id, t.orgId())
			.query(this::agreement).optional().orElseThrow(() -> ApiException.notFound("Rent agreement"));
		if (!a.occupantId().equals(primaryOccupant(t, a.flatId()))) {
			throw ApiException.notFound("Rent agreement");
		}
		boolean fixing = "REJECTED".equals(a.status()) && "TENANT".equals(a.fixBy());
		if (!"WAITING_TENANT".equals(a.status()) && !fixing) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_SUBMITTED", "Your part is already with the agreement team");
		}
		var p = part.tenant();
		if (p.addressProofKey() == null || p.addressProofKey().isBlank()) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload a permanent address proof", "tenant.addressProofKey");
		}
		requireKeys(t.orgId(), "tenant", p.aadhaarKey(), p.panKey(), p.photoKey(), p.addressProofKey());
		requireWitnessKeys(t.orgId(), "witness", part.witness());
		db.sql("""
				update rent_agreements set tenant_part = cast(? as jsonb), status = 'SUBMITTED', submitted_at = now(),
				       reject_reason = null, fix_by = null, owner_seen_at = null where id = ?""")
			.params(json.writeValueAsString(part), id).update();
	}

	// --- operator (Super Admin) -------------------------------------------------------------------------

	@Transactional(readOnly = true)
	public List<OpsRow> list(String status) {
		return db.sql("""
				select a.id, g.name, %s, a.owner_part->'owner'->>'name', o.name, a.status, a.sent_at, a.submitted_at
				  from rent_agreements a join organizations g on g.id = a.org_id join occupants o on o.id = a.occupant_id
				  join flats f on f.id = a.flat_id join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id
				 where a.status not in ('WAITING_TENANT', 'CANCELLED') and (cast(? as text) is null or a.status = ?)
				 order by (a.status = 'SUBMITTED') desc, a.submitted_at desc limit 300""".formatted(FLAT))
			.params(status, status)
			.query((rs, n) -> new OpsRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
					rs.getString(6), ts(rs.getTimestamp(7)), ts(rs.getTimestamp(8))))
			.list();
	}

	@Transactional(readOnly = true)
	public long waiting() {
		return db.sql("select count(*) from rent_agreements where status = 'SUBMITTED'").query(Long.class).single();
	}

	@Transactional(readOnly = true)
	public OpsDetail detail(UUID id) {
		UUID org = orgOf(id);
		var a = db.sql("select " + COLS + " from rent_agreements a where a.id = ?").param(id).query(this::agreement).single();
		record Head(String org, String flat, String address, java.math.BigDecimal area, String name, String phone) {
		}
		var h = db.sql("""
				select g.name, %s, %s, f.area_sqft, o.name, o.phone
				  from rent_agreements a join organizations g on g.id = a.org_id join occupants o on o.id = a.occupant_id
				  join flats f on f.id = a.flat_id join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id
				 where a.id = ?""".formatted(FLAT, ADDRESS))
			.param(id)
			.query((rs, n) -> new Head(rs.getString(1), rs.getString(2), rs.getString(3), rs.getBigDecimal(4), rs.getString(5), rs.getString(6)))
			.single();
		var owners = db.sql("select name, phone, email from users where org_id = ? and role = 'OWNER_ADMIN' and deleted_at is null")
			.param(org).query((rs, n) -> new Person(rs.getString(1), rs.getString(2), rs.getString(3))).list();
		return new OpsDetail(a, h.org(), h.flat(), h.address(), h.area(), h.name(), h.phone(), owners);
	}

	/** Signed download for a file of this request only. */
	@Transactional(readOnly = true)
	public String fileUrl(UUID id, String key) {
		UUID org = orgOf(id);
		var a = db.sql("select " + COLS + " from rent_agreements a where a.id = ?").param(id).query(this::agreement).single();
		var keys = new ArrayList<String>();
		collectKeys(a.ownerPart(), keys);
		collectKeys(a.tenantPart(), keys);
		keys.add(a.agreementKey());
		if (key == null || !keys.contains(key)) {
			throw ApiException.notFound("File");
		}
		return files.downloadUrl(org, key);
	}

	static void collectKeys(JsonNode n, List<String> out) {
		if (n == null) {
			return;
		}
		n.properties().forEach(e -> {
			if (e.getValue().isString() && e.getKey().endsWith("Key")) {
				out.add(e.getValue().asString());
			}
			else if (e.getValue().isObject()) {
				collectKeys(e.getValue(), out);
			}
		});
	}

	public FileService.UploadUrl agreementUploadUrl(UUID id, String contentType, long size) {
		return files.uploadUrl(orgOf(id), "agreements", contentType, size);
	}

	@Transactional
	public void inProcess(UUID operator, UUID id) {
		decide(operator, id, "update rent_agreements set status = 'IN_PROCESS', owner_seen_at = null, reviewed_by = ?, reviewed_at = now() where id = ? and status = 'SUBMITTED'",
				new Object[] { operator, id }, "IN_PROCESS", null, "Rent agreement is being registered",
				"The agreement team is registering your rent agreement.");
	}

	@Transactional
	public void register(UUID operator, UUID id, String agreementKey) {
		UUID org = orgOf(id);
		if (agreementKey == null || !agreementKey.startsWith("agreements/") || !FileService.belongsTo(org, agreementKey)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload the registered agreement", "agreementKey");
		}
		decide(operator, id, """
				update rent_agreements set status = 'REGISTERED', agreement_key = ?, registered_at = now(), owner_seen_at = null,
				       reviewed_by = ?, reviewed_at = now() where id = ? and status in ('SUBMITTED', 'IN_PROCESS')""",
				new Object[] { agreementKey, operator, id }, "REGISTER", null, "Rent agreement registered",
				"Your registered rent agreement is ready. Open Rent agreement to download it.");
		// also the tenant's AGREEMENT document: the existing "Rent agreement" button and documents list show it
		db.sql("""
				insert into occupant_documents (org_id, occupant_id, doc_type, file_key, file_name, status, uploaded_by)
				select org_id, occupant_id, 'AGREEMENT', agreement_key, 'Registered rent agreement', 'APPROVED', ? from rent_agreements where id = ?""")
			.params(operator, id).update();
	}

	@Transactional
	public void reject(UUID operator, UUID id, String reason, String fixBy) {
		String body = "OWNER".equals(fixBy) ? "Your owner will fix it and send it again." : "Open Rent agreement, fix your part and submit again.";
		decide(operator, id, """
				update rent_agreements set status = 'REJECTED', reject_reason = ?, fix_by = ?, owner_seen_at = null,
				       reviewed_by = ?, reviewed_at = now() where id = ? and status in ('SUBMITTED', 'IN_PROCESS')""",
				new Object[] { reason, fixBy, operator, id }, "REJECT", reason, "Rent agreement needs changes: " + reason, body);
	}

	private void decide(UUID operator, UUID id, String sql, Object[] params, String op, String reason, String title, String body) {
		UUID org = orgOf(id);
		if (db.sql(sql).params(params).update() == 0) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_WAITING", "This agreement is not waiting for this step");
		}
		notifyTenant(id, title, body);
		db.sql("insert into audit_logs (org_id, user_id, entity, entity_id, action, after) values (?, ?, 'rent_agreements', ?, 'UPDATE', cast(? as jsonb))")
			.params(org, operator, id, json.writeValueAsString(reason == null ? Map.of("op", op) : Map.of("op", op, "reason", reason))).update();
	}

	/** The main tenant's login, if they have one yet. */
	private void notifyTenant(UUID id, String title, String body) {
		db.sql("""
				insert into notifications (org_id, user_id, type, title, body, data)
				select a.org_id, u.user_id, 'AGREEMENT', ?, ?, cast(? as jsonb)
				  from rent_agreements a join user_flats u on u.occupant_id = a.occupant_id and u.relation = 'PRIMARY' where a.id = ?""")
			.params(title, body, json.writeValueAsString(Map.of("rent_agreement_id", id.toString())), id).update();
	}

	// --- helpers ----------------------------------------------------------------------------------------

	private Agreement lock(UUID id, UUID org) {
		return db.sql("select " + COLS + " from rent_agreements a where a.id = ? and a.org_id = ? for update").params(id, org)
			.query(this::agreement).optional().orElseThrow(() -> ApiException.notFound("Rent agreement"));
	}

	private static void requireKeys(UUID org, String field, String... keys) {
		for (String key : keys) {
			if (key == null || !key.startsWith("agreements/") || !FileService.belongsTo(org, key)) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Upload all the required documents", field);
			}
		}
	}

	private static void requireWitnessKeys(UUID org, String field, AgreementForm.Witness w) {
		requireKeys(org, field, w.aadhaarKey());
		if (w.photoKey() != null && !w.photoKey().isBlank()) {
			requireKeys(org, field, w.photoKey());
		}
	}

	private UUID orgOf(UUID id) {
		return db.sql("select org_id from rent_agreements where id = ?").param(id).query(UUID.class).optional()
			.orElseThrow(() -> ApiException.notFound("Rent agreement"));
	}

	private Agreement agreement(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
		String tenant = rs.getString(7);
		return new Agreement(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getObject(3, UUID.class), rs.getObject(4, UUID.class),
				rs.getString(5), json.readTree(rs.getString(6)), tenant == null ? null : json.readTree(tenant), rs.getString(8), rs.getString(9),
				rs.getString(10), ts(rs.getTimestamp(11)), ts(rs.getTimestamp(12)), ts(rs.getTimestamp(13)));
	}

	private static Instant ts(java.sql.Timestamp t) {
		return t == null ? null : t.toInstant();
	}

}
