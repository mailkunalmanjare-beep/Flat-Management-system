package com.flatapp.ops;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.auth.AccountService;
import com.flatapp.common.ApiException;
import com.flatapp.platform.OrganizationService;
import com.flatapp.queue.QueueService;
import com.flatapp.resident.InviteService;
import com.flatapp.resident.ResidentLogin;

import tools.jackson.databind.json.JsonMapper;

/**
 * ADR-041 Super Admin. Reads are aggregate SQL: counts, totals and owner contacts, never tenants' names, bills or
 * documents. Every change is written to audit_logs with only {op, reason}.
 */
@Service
class OpsService {

	private static final Logger log = LoggerFactory.getLogger(OpsService.class);

	record Dashboard(long organizations, long suspended, Map<String, Long> byPlan, long flats, long tenants, long residentLogins,
			BigDecimal collectedThisMonth, List<Month> newOrganizations, List<Expiring> expiringSoon, int failedJobs) {
	}

	record Month(String month, long count) {
	}

	record Expiring(UUID id, String name, String planCode, LocalDate planValidTill) {
	}

	record OrgRow(UUID id, String name, String planCode, LocalDate planValidTill, String status, long flats, Instant lastActivity,
			String ownerEmail, String ownerPhone) {
	}

	record Person(UUID id, String name, String email, String phone, String role, boolean active) {
	}

	record OrgDetail(UUID id, String name, String planCode, LocalDate planValidTill, String status, String statusReason,
			Instant createdAt, Instant lastActivity, List<Person> admins, long flats, Integer maxFlats, long properties,
			long tenants, long residentLogins, long messagesThisMonth, Integer monthlyMessages) {
	}

	record Activity(String entity, String action, String op, String who, Instant at) {
	}

	record UserRow(UUID id, String name, String email, String phone, String role, UUID orgId, String orgName, boolean active,
			boolean removed, Instant createdAt, Instant lastSignIn) {
	}

	record Announcement(UUID id, String message, String planCode, Instant startsAt, Instant endsAt, Instant createdAt) {
	}

	/** status: PENDING, ACCEPTED (orgId set) or REVOKED. */
	record OwnerInvite(UUID id, String name, String email, String phone, String planCode, LocalDate validTill, String status,
			UUID orgId, String orgName, Instant createdAt, Instant emailSentAt) {
	}

	/** emailError: why Supabase didn't send (no email address, or the mail server refused); the invite exists either way. */
	record Sent(UUID id, boolean emailSent, String emailError) {
	}

	private final JdbcClient db;
	private final OrganizationService organizations;
	private final AccountService accounts;
	private final InviteService invites;
	private final ResidentLogin auth;
	private final QueueService queues;
	private final JsonMapper json;
	private final String adminSite;

	OpsService(JdbcClient db, OrganizationService organizations, AccountService accounts, InviteService invites, ResidentLogin auth,
			QueueService queues, JsonMapper json,
			@org.springframework.beans.factory.annotation.Value("${app.admin-site-url:https://flatapp-admin-three.vercel.app}") String adminSite) {
		this.adminSite = adminSite.replaceAll("/+$", "");
		this.db = db;
		this.organizations = organizations;
		this.accounts = accounts;
		this.invites = invites;
		this.auth = auth;
		this.queues = queues;
		this.json = json;
	}

	// --- read ---------------------------------------------------------------------------------------

	@Transactional(readOnly = true)
	Dashboard dashboard() {
		var t = db.sql("""
				select (select count(*) from organizations) as orgs,
				       (select count(*) from organizations where status = 'SUSPENDED') as suspended,
				       (select count(*) from flats where deleted_at is null) as flats,
				       (select count(*) from occupants where status = 'ACTIVE' and deleted_at is null) as tenants,
				       (select count(*) from users where role = 'RESIDENT' and deleted_at is null) as residents,
				       (select coalesce(sum(case when type = 'REVERSAL' then -amount else amount end), 0) from payments
				         where type in ('INVOICE', 'REVERSAL')
				           and paid_at >= date_trunc('month', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata') as collected""")
			.query((rs, n) -> new Object[] { rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getBigDecimal(6) })
			.single();
		Map<String, Long> byPlan = new java.util.LinkedHashMap<>();
		db.sql("select plan_code, count(*) from organizations group by plan_code order by plan_code")
			.query((rs, n) -> byPlan.put(rs.getString(1), rs.getLong(2))).list();
		List<Month> months = db.sql("""
				select to_char(m, 'YYYY-MM'), (select count(*) from organizations o
				         where date_trunc('month', o.created_at at time zone 'Asia/Kolkata') = m)
				  from generate_series(date_trunc('month', now() at time zone 'Asia/Kolkata') - interval '11 months',
				                       date_trunc('month', now() at time zone 'Asia/Kolkata'), interval '1 month') m""")
			.query((rs, n) -> new Month(rs.getString(1), rs.getLong(2))).list();
		List<Expiring> expiring = db.sql("""
				select id, name, plan_code, plan_valid_till from organizations
				 where plan_valid_till between current_date and current_date + 7 and status = 'ACTIVE' order by plan_valid_till""")
			.query((rs, n) -> new Expiring(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, LocalDate.class)))
			.list();
		int failed;
		try {
			failed = queues.deadJobs().size();
		}
		catch (RuntimeException e) {
			failed = -1; // queues not reachable: the dashboard still shows
		}
		return new Dashboard((long) t[0], (long) t[1], byPlan, (long) t[2], (long) t[3], (long) t[4], (BigDecimal) t[5], months,
				expiring, failed);
	}

	/** P1-OPS-01 with search: name, owner email or owner phone; filters by plan and status. */
	@Transactional(readOnly = true)
	List<OrgRow> organizations(String q, String plan, String status) {
		String like = q == null || q.isBlank() ? null : "%" + q.trim().toLowerCase() + "%";
		return db.sql("""
				select o.id, o.name, o.plan_code, o.plan_valid_till, o.status,
				       (select count(*) from flats f where f.org_id = o.id and f.deleted_at is null),
				       (select max(a.at) from audit_logs a where a.org_id = o.id),
				       ow.email, ow.phone
				  from organizations o
				  left join lateral (select u.email, u.phone from users u where u.org_id = o.id and u.role = 'OWNER_ADMIN'
				                      and u.deleted_at is null order by u.created_at limit 1) ow on true
				 where (cast(:like as text) is null or lower(o.name) like :like or lower(coalesce(ow.email, '')) like :like
				        or coalesce(ow.phone, '') like :like)
				   and (cast(:plan as text) is null or o.plan_code = :plan)
				   and (cast(:status as text) is null or o.status = :status)
				 order by o.created_at desc limit 500""")
			.param("like", like).param("plan", blank(plan)).param("status", blank(status))
			.query((rs, n) -> new OrgRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, LocalDate.class),
					rs.getString(5), rs.getLong(6), ts(rs.getTimestamp(7)), rs.getString(8), rs.getString(9)))
			.list();
	}

	@Transactional(readOnly = true)
	OrgDetail organization(UUID id) {
		var admins = db.sql("""
				select id, name, email, phone, role, active from users
				 where org_id = ? and role in ('OWNER_ADMIN', 'SUB_ADMIN') and deleted_at is null order by created_at""")
			.param(id).query((rs, n) -> new Person(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
					rs.getString(5), rs.getBoolean(6)))
			.list();
		return db.sql("""
				select o.id, o.name, o.plan_code, o.plan_valid_till, o.status, o.status_reason, o.created_at,
				       (select max(a.at) from audit_logs a where a.org_id = o.id),
				       (select count(*) from flats f where f.org_id = o.id and f.deleted_at is null), p.max_flats,
				       (select count(*) from properties x where x.org_id = o.id and x.deleted_at is null),
				       (select count(*) from occupants x where x.org_id = o.id and x.status = 'ACTIVE' and x.deleted_at is null),
				       (select count(*) from users x where x.org_id = o.id and x.role = 'RESIDENT' and x.deleted_at is null),
				       (select count(*) from message_logs m where m.org_id = o.id and m.channel in ('SMS', 'WHATSAPP')
				          and m.created_at >= date_trunc('month', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata'),
				       p.monthly_messages
				  from organizations o join plans p on p.code = o.plan_code where o.id = ?""")
			.param(id)
			.query((rs, n) -> new OrgDetail(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, LocalDate.class),
					rs.getString(5), rs.getString(6), ts(rs.getTimestamp(7)), ts(rs.getTimestamp(8)), admins, rs.getLong(9),
					(Integer) rs.getObject(10), rs.getLong(11), rs.getLong(12), rs.getLong(13), rs.getLong(14), (Integer) rs.getObject(15)))
			.optional().orElseThrow(() -> ApiException.notFound("Organization"));
	}

	/** Who did what, when — never the old / new values (they hold tenants' data). */
	@Transactional(readOnly = true)
	List<Activity> activity(UUID orgId) {
		return db.sql("""
				select a.entity, a.action, a.after ->> 'op', coalesce(u.name, 'System'), a.at
				  from audit_logs a left join users u on u.id = a.user_id
				 where a.org_id = ? order by a.at desc limit 50""")
			.param(orgId)
			.query((rs, n) -> new Activity(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), ts(rs.getTimestamp(5))))
			.list();
	}

	/**
	 * P1-OPS-07: digits search phones of every account; words search names / emails of owners and staff only. A
	 * resident shows as role + organization + phone (no name, no flat).
	 */
	@Transactional(readOnly = true)
	List<UserRow> users(String q) {
		String text = q == null ? "" : q.trim();
		String digits = text.replaceAll("\\D", "");
		if (text.length() < 3) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Type at least 3 characters", "q");
		}
		boolean byPhone = digits.length() >= 4 && digits.length() * 2 >= text.replaceAll("[\\s+()-]", "").length();
		return db.sql("""
				select u.id, case when u.role = 'RESIDENT' then null else u.name end,
				       case when u.role = 'RESIDENT' then null else u.email end,
				       u.phone, u.role, u.org_id, o.name, u.active, u.deleted_at is not null, u.created_at, au.last_sign_in_at
				  from users u left join organizations o on o.id = u.org_id left join auth.users au on au.id = u.id
				 where case when :byPhone then u.phone like :digits
				            else u.role <> 'RESIDENT' and (lower(u.name) like :like or lower(coalesce(u.email, '')) like :like) end
				 order by u.deleted_at nulls first, u.created_at desc limit 20""")
			.param("byPhone", byPhone).param("digits", "%" + digits + "%").param("like", "%" + text.toLowerCase() + "%")
			.query((rs, n) -> new UserRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
					rs.getObject(6, UUID.class), rs.getString(7), rs.getBoolean(8), rs.getBoolean(9), ts(rs.getTimestamp(10)),
					ts(rs.getTimestamp(11))))
			.list();
	}

	// --- change ---------------------------------------------------------------------------------------

	/** P1-OPS-02 with a reason (shown to the operator, kept in the audit log). */
	@Transactional
	void setOrgStatus(UUID operator, UUID orgId, String status, String reason) {
		organizations.setStatus(orgId, status);
		db.sql("update organizations set status_reason = ? where id = ?").params(reason, orgId).update();
		audit(orgId, operator, "organizations", orgId, Map.of("op", "ACTIVE".equals(status) ? "REACTIVATE" : "SUSPEND", "reason", reason));
	}

	/** Disables / enables a login: the API refuses it at once, Supabase stops refreshing its session. */
	@Transactional
	void setUserActive(UUID operator, UUID userId, boolean active, String reason) {
		var target = target(operator, userId);
		db.sql("update users set active = ?, status_reason = ? where id = ?").params(active, active ? null : reason, userId).update();
		audit(target.orgId(), operator, "users", userId, Map.of("op", active ? "ENABLE" : "DISABLE", "reason", reason));
		accounts.forget(userId);
		ban(userId, !active);
	}

	/** Removes a resident's account so the mobile number can be invited again (owners are disabled, never removed). */
	@Transactional
	void removeResident(UUID operator, UUID userId, String reason) {
		var target = target(operator, userId);
		if (!"RESIDENT".equals(target.role())) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_A_RESIDENT", "Only a resident's account can be removed. Disable an owner's login instead.");
		}
		invites.removeAccount(userId, reason);
		audit(target.orgId(), operator, "users", userId, Map.of("op", "REMOVE", "reason", reason));
		accounts.forget(userId);
		ban(userId, true);
	}

	@Transactional(readOnly = true)
	List<Announcement> announcements() {
		return db.sql("select id, message, plan_code, starts_at, ends_at, created_at from announcements order by created_at desc limit 100")
			.query((rs, n) -> new Announcement(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), ts(rs.getTimestamp(4)),
					ts(rs.getTimestamp(5)), ts(rs.getTimestamp(6))))
			.list();
	}

	@Transactional
	UUID saveAnnouncement(UUID operator, UUID id, String message, String planCode, Instant startsAt, Instant endsAt) {
		Instant from = startsAt == null ? Instant.now() : startsAt;
		if (!endsAt.isAfter(from)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "The end must be after the start", "endsAt");
		}
		if (id == null) {
			return db.sql("insert into announcements (message, plan_code, starts_at, ends_at, created_by) values (?, ?, ?, ?, ?) returning id")
				.params(message.trim(), blank(planCode), java.sql.Timestamp.from(from), java.sql.Timestamp.from(endsAt), operator)
				.query(UUID.class).single();
		}
		if (db.sql("update announcements set message = ?, plan_code = ?, starts_at = ?, ends_at = ? where id = ?")
			.params(message.trim(), blank(planCode), java.sql.Timestamp.from(from), java.sql.Timestamp.from(endsAt), id).update() == 0) {
			throw ApiException.notFound("Announcement");
		}
		return id;
	}

	@Transactional
	void deleteAnnouncement(UUID id) {
		db.sql("delete from announcements where id = ?").param(id).update();
	}

	/** An owner closes a banner; it stays closed for them. */
	@Transactional
	void dismiss(UUID userId, UUID announcementId) {
		db.sql("insert into announcement_dismissals (announcement_id, user_id) values (?, ?) on conflict do nothing")
			.params(announcementId, userId).update();
	}

	// --- P1-OPS-09 owner invites (ADR-042) -------------------------------------------------------------

	@Transactional(readOnly = true)
	List<OwnerInvite> ownerInvites() {
		return db.sql("""
				select i.id, i.name, i.email, i.phone, i.plan_code, i.plan_valid_till,
				       case when i.revoked_at is not null then 'REVOKED' when i.accepted_at is not null then 'ACCEPTED' else 'PENDING' end,
				       i.org_id, o.name, i.created_at, i.email_sent_at
				  from owner_invites i left join organizations o on o.id = i.org_id
				 order by i.created_at desc limit 200""")
			.query((rs, n) -> new OwnerInvite(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
					rs.getString(5), rs.getObject(6, LocalDate.class), rs.getString(7), rs.getObject(8, UUID.class), rs.getString(9),
					ts(rs.getTimestamp(10)), ts(rs.getTimestamp(11))))
			.list();
	}

	/** Not one transaction: the invite is saved first, so a failed email still leaves an invite to copy and share. */
	Sent inviteOwner(UUID operator, String name, String email, String phone, String planCode, LocalDate validTill) {
		String e = blank(email) == null ? null : email.trim().toLowerCase();
		String p = blank(phone);
		if (e == null && p == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "CONTACT_REQUIRED", "Add an email or a mobile number", "email");
		}
		if (db.sql("select count(*) from plans where code = ?").param(planCode).query(Long.class).single() == 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Unknown plan", "planCode");
		}
		if (db.sql("select count(*) from users where deleted_at is null and (lower(email) = ? or phone = ?)").params(e, p)
			.query(Long.class).single() > 0) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_HAS_ACCOUNT", "This email or mobile number already has an account", e == null ? "phone" : "email");
		}
		UUID id;
		try {
			id = db.sql("""
					insert into owner_invites (name, email, phone, plan_code, plan_valid_till, invited_by)
					values (?, ?, ?, ?, ?, ?) returning id""")
				.params(name, e, p, planCode, "FREE".equals(planCode) ? null : validTill, operator).query(UUID.class).single();
		}
		catch (org.springframework.dao.DuplicateKeyException x) {
			throw new ApiException(HttpStatus.CONFLICT, "INVITE_EXISTS", "There is already an open invite for this email or mobile number", e == null ? "phone" : "email");
		}
		audit(null, operator, "owner_invites", id, Map.of("op", "INVITE"));
		return email(id, e, name);
	}

	Sent resendInvite(UUID id) {
		record Open(String email, String name) {
		}
		var open = db.sql("select email, name from owner_invites where id = ? and accepted_at is null and revoked_at is null").param(id)
			.query((rs, n) -> new Open(rs.getString(1), rs.getString(2))).optional()
			.orElseThrow(() -> ApiException.notFound("Open invite"));
		return email(id, open.email(), open.name());
	}

	@Transactional
	void revokeInvite(UUID operator, UUID id, String reason) {
		if (db.sql("update owner_invites set revoked_at = now() where id = ? and accepted_at is null and revoked_at is null").param(id).update() == 0) {
			throw ApiException.notFound("Open invite");
		}
		audit(null, operator, "owner_invites", id, Map.of("op", "REVOKE", "reason", reason));
	}

	private Sent email(UUID id, String email, String name) {
		if (email == null) {
			return new Sent(id, false, "No email address: copy the message and send it yourself.");
		}
		try {
			auth.emailOwnerInvite(email, name, adminSite + "/");
		}
		catch (RuntimeException x) {
			log.warn("Owner invite email failed for invite {}: {}", id, x.getMessage());
			return new Sent(id, false, "The email could not be sent. Copy the message and send it yourself.");
		}
		db.sql("update owner_invites set email_sent_at = now() where id = ?").param(id).update();
		return new Sent(id, true, null);
	}

	// --- helpers --------------------------------------------------------------------------------------

	private record Target(String role, UUID orgId) {
	}

	private Target target(UUID operator, UUID userId) {
		if (operator.equals(userId)) {
			throw new ApiException(HttpStatus.CONFLICT, "OWN_ACCOUNT", "You can't change your own login here");
		}
		var t = db.sql("select role, org_id from users where id = ? and deleted_at is null").param(userId)
			.query((rs, n) -> new Target(rs.getString(1), rs.getObject(2, UUID.class))).optional()
			.orElseThrow(() -> ApiException.notFound("User"));
		if ("SUPER_ADMIN".equals(t.role())) {
			throw new ApiException(HttpStatus.CONFLICT, "OPERATOR_ACCOUNT", "Operator logins are managed in Supabase");
		}
		return t;
	}

	/** Best effort: the API already refuses the login; a failed ban only means the old session refreshes until it fails. */
	private void ban(UUID userId, boolean banned) {
		try {
			auth.setBanned(userId, banned);
		}
		catch (RuntimeException e) {
			log.error("Supabase ban={} failed for user {}: {}", banned, userId, e.getMessage());
		}
	}

	private void audit(UUID orgId, UUID operator, String entity, UUID id, Map<String, String> after) {
		db.sql("insert into audit_logs (org_id, user_id, entity, entity_id, action, after) values (?, ?, ?, ?, 'UPDATE', cast(? as jsonb))")
			.params(orgId, operator, entity, id, json.writeValueAsString(after)).update();
	}

	private static String blank(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}

	private static Instant ts(java.sql.Timestamp t) {
		return t == null ? null : t.toInstant();
	}

}
