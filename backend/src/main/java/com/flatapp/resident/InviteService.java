package com.flatapp.resident;

import java.util.List;
import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import com.flatapp.auth.AccountService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.notification.NotificationService;
import com.flatapp.occupant.OccupantService;
import com.flatapp.property.PropertyService;

/**
 * Resident onboarding (P2-RES-01..05, P2-ADM-01, ADR-033/034). The admin invites a tenant with their full name and
 * mobile number; the resident signs in with name (case-sensitive) + mobile ({@link #login}). Invites last until
 * revoked or move-out.
 */
@Service
public class InviteService {

	public record InviteLink(UUID id, String appUrl) {
	}

	public record Joined(int flats) {
	}

	/** An invite that may sign in with this mobile number. */
	record Candidate(UUID id, UUID orgId, UUID occupantId, UUID flatId, String relation, String name, boolean locked) {
	}

	/** The live account that has a mobile number: its role, organization and the invite names it signed in with. */
	record PhoneUser(String role, UUID orgId, List<String> names) {
	}

	/** Why a name + mobile can't be invited: OWNER_NUMBER, OTHER_OWNER or SAME_NUMBER_OTHER_PERSON (+ that person's name). */
	record Conflict(String code, String otherName) {
	}

	/**
	 * ADR-039: one mobile number is one person's account. Refused: an owner/admin/guard number, a resident of another
	 * organization, or a different person (name) using it in this organization, as an account or an open invite
	 * ([otherInvites]). The same name with other capitals is the same person.
	 */
	static Conflict phoneConflict(PhoneUser existing, UUID orgId, String name, List<String> otherInvites) {
		if (existing != null) {
			if (!"RESIDENT".equals(existing.role())) {
				return new Conflict("OWNER_NUMBER", null);
			}
			if (!orgId.equals(existing.orgId())) {
				return new Conflict("OTHER_OWNER", null);
			}
			if (!mayUse(existing, name)) {
				return new Conflict("SAME_NUMBER_OTHER_PERSON", existing.names().isEmpty() ? null : existing.names().get(0));
			}
		}
		return otherInvites.stream().filter(n -> !samePerson(n, name)).findFirst()
			.map(n -> new Conflict("SAME_NUMBER_OTHER_PERSON", n)).orElse(null);
	}

	/** True when [name] is the person who owns the account [existing] (no account: anyone may create it). */
	static boolean mayUse(PhoneUser existing, String name) {
		return existing == null || existing.names().stream().anyMatch(n -> samePerson(n, name));
	}

	static boolean samePerson(String a, String b) {
		return normalizeName(a).equalsIgnoreCase(normalizeName(b));
	}

	static ApiException inUse(Conflict c) {
		String msg = switch (c.code()) {
			case "OWNER_NUMBER" -> "This mobile number belongs to an owner/admin account. Use the tenant's own number.";
			case "OTHER_OWNER" -> "This mobile number already has a resident account with another owner. "
					+ "One number can have only one account. Ask the tenant for another number.";
			default -> "This mobile number is already used by " + (c.otherName() == null ? "another person" : c.otherName())
					+ " in your properties. Each person needs their own number.";
		};
		return new ApiException(HttpStatus.CONFLICT, "PHONE_IN_USE", msg, "phone");
	}

	static final ApiException WRONG = new ApiException(HttpStatus.UNAUTHORIZED, "WRONG_LOGIN",
			"Name or mobile number is not right. Type your name exactly as your owner saved it.");

	private final JdbcClient db;
	private final OccupantService occupants;
	private final AccountService accounts;
	private final PropertyService properties;
	private final NotificationService notifications;
	private final ResidentLogin login;
	private final TransactionTemplate tx;
	private final String appUrl;

	InviteService(JdbcClient db, OccupantService occupants, AccountService accounts, PropertyService properties,
			NotificationService notifications, ResidentLogin login, PlatformTransactionManager txm,
			@Value("${app.resident-app-url:http://localhost:5001}") String appUrl) {
		this.db = db;
		this.occupants = occupants;
		this.accounts = accounts;
		this.properties = properties;
		this.notifications = notifications;
		this.login = login;
		this.tx = new TransactionTemplate(txm);
		this.appUrl = appUrl;
	}

	/**
	 * P2-RES-01: invite the occupant with the name they will type (case-sensitive; defaults to the occupant's name)
	 * and their mobile number. One live invite per occupant.
	 */
	@Transactional
	public InviteLink invite(Tenant t, UUID occupantId, String name, String phone) {
		var o = occupants.occupantInfo(t.orgId(), occupantId);
		if (!"ACTIVE".equals(o.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "OCCUPANT_MOVED_OUT", "This tenant has moved out");
		}
		String who = normalizeName(blankToNull(name) != null ? name : o.name());
		String mobile = blankToNull(phone != null ? phone : o.phone());
		if (mobile == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "CONTACT_REQUIRED", "Add the tenant's mobile number", "phone");
		}
		requireFreeNumber(t, occupantId, who, mobile);
		db.sql("update resident_invites set revoked_at = now() where org_id = ? and occupant_id = ? and relation = 'PRIMARY' and revoked_at is null")
			.params(t.orgId(), occupantId).update();
		db.sql("delete from user_flats where occupant_id = ? and org_id = ? and relation = 'PRIMARY'").params(occupantId, t.orgId()).update();
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, phone, created_by)
				values (?, ?, ?, 'PRIMARY', ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, o.flatId(), who, mobile, t.userId())
			.query(UUID.class).single();
		send(t.orgId(), id, o.flatId(), who, mobile);
		return new InviteLink(id, appUrl);
	}

	/**
	 * ADR-034: name (case-sensitive, spaces ignored) + mobile. Links the resident to the invite's flat, creating
	 * their account on first sign-in, and returns a Supabase session. Every wrong answer gets the same message; every 5th
	 * wrong try in a row locks the number for 15 minutes.
	 */
	public ResidentLogin.Session login(String name, String phone) {
		login.requireConfigured();
		List<Candidate> mine = check(name, phone);
		UUID org = mine.get(0).orgId();
		UUID userId = accounts.findByPhone(phone).map(u -> {
			if (!"RESIDENT".equals(u.getRole()) || !org.equals(u.getOrgId())) {
				throw new ApiException(HttpStatus.CONFLICT, "OTHER_ACCOUNT",
						"This mobile number is already used by another account. Ask your owner to check the number they saved for you.");
			}
			// ADR-039: this account belongs to the person who signed in with it. Another name invited with the same number
			// must never get it (same answer as a wrong name, and it counts as a wrong try).
			if (!mayUse(phoneUser(phone), name)) {
				wrongTry(phone);
				throw WRONG;
			}
			return u.getId();
		}).orElseGet(login::create);
		tx.executeWithoutResult(s -> link(userId, normalizeName(name), phone, mine));
		return login.signIn(userId);
	}

	/** The invites (one organization) this name + mobile opens; counts and locks wrong tries. No network calls. */
	List<Candidate> check(String name, String phone) {
		String who = normalizeName(name);
		List<Candidate> all = db.sql("""
				select i.id, i.org_id, i.occupant_id, i.flat_id, i.relation, i.name,
				       coalesce(i.locked_until > now(), false) as locked
				from resident_invites i join occupants o on o.id = i.occupant_id
				where i.phone = ? and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null""")
			.param(phone).query(Candidate.class).list();
		if (all.stream().anyMatch(Candidate::locked)) {
			throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_TRIES", "Too many wrong tries. Try again in 15 minutes.");
		}
		List<Candidate> ok = all.stream().filter(c -> who.equals(normalizeName(c.name()))).toList();
		if (ok.isEmpty()) {
			if (!all.isEmpty()) {
				wrongTry(phone);
			}
			throw WRONG;
		}
		UUID org = ok.get(0).orgId();
		return ok.stream().filter(c -> c.orgId().equals(org)).toList();
	}

	/** Makes the user a resident of the invites' flats and clears the wrong-try count (inside the caller's transaction). */
	void link(UUID userId, String who, String phone, List<Candidate> mine) {
		UUID org = mine.get(0).orgId();
		accounts.ensureResident(userId, org, who, null, phone);
		for (Candidate c : mine) {
			db.sql("""
					insert into user_flats (user_id, flat_id, org_id, occupant_id, relation, invite_id) values (?, ?, ?, ?, ?, ?)
					on conflict (user_id, flat_id) do nothing""")
				.params(userId, c.flatId(), org, c.occupantId(), c.relation(), c.id()).update();
			db.sql("update resident_invites set accepted_at = coalesce(accepted_at, now()), accepted_by = ? where id = ?")
				.params(userId, c.id()).update();
			if ("PRIMARY".equals(c.relation())) {
				occupants.linkUser(org, c.occupantId(), userId);
			}
		}
		db.sql("update resident_invites set failed_logins = 0, locked_until = null where phone = ? and failed_logins > 0").param(phone).update();
	}

	/** Counts a wrong try against every invite of the number (no transaction: it must stick although the call fails). */
	private void wrongTry(String phone) {
		Integer n = db.sql("""
				update resident_invites set failed_logins = failed_logins + 1
				where phone = ? and revoked_at is null returning failed_logins""")
			.param(phone).query(Integer.class).list().stream().max(Integer::compare).orElse(0);
		String lock = lockFor(n);
		if (lock != null) {
			db.sql("update resident_invites set locked_until = " + lock
					+ " where phone = ? and revoked_at is null")
				.param(phone).update();
		}
	}

	/** SQL for the lock after the nth wrong try in a row: every 5th → 15 minutes. */
	static String lockFor(int wrongInARow) {
		return wrongInARow > 0 && wrongInARow % 5 == 0 ? "now() + interval '15 minutes'" : null;
	}

	/** "  Rahul   Sharma " → "Rahul Sharma": spaces don't matter, capitals do. */
	static String normalizeName(String name) {
		return name == null ? "" : name.trim().replaceAll("\\s+", " ");
	}

	/**
	 * ADR-041 operator support: removes a resident's account so their mobile number is free again. Their flats are
	 * unlinked and the invites they signed in with closed (an owner can invite them again); the user row is soft-deleted.
	 */
	@Transactional
	public void removeAccount(UUID userId, String reason) {
		db.sql("delete from user_flats where user_id = ?").param(userId).update();
		db.sql("update occupants set user_id = null where user_id = ?").param(userId).update();
		db.sql("update resident_invites set revoked_at = now() where accepted_by = ? and revoked_at is null").param(userId).update();
		if (db.sql("update users set deleted_at = now(), active = false, status_reason = ? where id = ? and role = 'RESIDENT' and deleted_at is null")
			.params(reason, userId).update() == 0) {
			throw new ApiException(HttpStatus.CONFLICT, "NOT_A_RESIDENT", "Only a resident's account can be removed");
		}
	}

	/** Cancels an open invite, or removes app access an accepted invite gave. */
	@Transactional
	public void revoke(Tenant t, UUID id) {
		if (db.sql("update resident_invites set revoked_at = now() where id = ? and org_id = ? and revoked_at is null")
			.params(id, t.orgId()).update() == 0) {
			throw ApiException.notFound("Invite");
		}
		db.sql("delete from user_flats where invite_id = ? and org_id = ?").params(id, t.orgId()).update();
	}

	/** P2-RES-02/03: called by the resident app after sign-in. {@link #login} already linked the flats; this only checks. */
	@Transactional(readOnly = true)
	public Joined join(Jwt jwt) {
		int linked = db.sql("select count(*) from user_flats where user_id = ?").param(UUID.fromString(jwt.getSubject()))
			.query(Integer.class).single();
		if (linked == 0) {
			throw new ApiException(HttpStatus.NOT_FOUND, "NO_INVITE", "Ask your owner for an invite");
		}
		return new Joined(linked);
	}

	/** P2-RES-04: the main tenant of a flat adds a family member (name + mobile), who signs in the same way (name + their mobile). */
	@Transactional
	public InviteLink addFamily(Tenant t, UUID flatId, String name, String familyRelation, String phone) {
		UUID occupantId = primaryOccupant(t, flatId);
		String who = normalizeName(name);
		if (blankToNull(phone) != null) {
			requireFreeNumber(t, null, who, phone);
		}
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, family_relation, phone, created_by)
				values (?, ?, ?, 'FAMILY', ?, ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, flatId, who, blankToNull(familyRelation), phone, t.userId())
			.query(UUID.class).single();
		send(t.orgId(), id, flatId, who, phone);
		return new InviteLink(id, appUrl);
	}

	/** Removes a family member (and their access) — only the main tenant of that flat can. */
	@Transactional
	public void removeFamily(Tenant t, UUID inviteId) {
		UUID flatId = db.sql("select flat_id from resident_invites where id = ? and org_id = ? and relation = 'FAMILY'")
			.params(inviteId, t.orgId()).query(UUID.class).optional().orElseThrow(() -> ApiException.notFound("Family member"));
		primaryOccupant(t, flatId);
		revoke(t, inviteId);
	}

	private UUID primaryOccupant(Tenant t, UUID flatId) {
		return db.sql("select occupant_id from user_flats where user_id = ? and flat_id = ? and org_id = ? and relation = 'PRIMARY'")
			.params(t.userId(), flatId, t.orgId()).query(UUID.class).optional()
			.orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "PRIMARY_ONLY", "Only the main tenant can manage family members"));
	}

	/** Invite SMS (SMS Gateway, ADR-031); the admin can also share it by WhatsApp. */
	private void send(UUID orgId, UUID inviteId, UUID flatId, String name, String phone) {
		if (phone == null) {
			return;
		}
		String flat = properties.flatInfo(orgId, flatId).label();
		notifications.sendAuto(orgId, new NotificationService.Message("SMS", phone, "RESIDENT_INVITE",
				"Hello " + name + ", you are invited to the resident app for flat " + flat + ": " + appUrl
						+ " Sign in with your name and this mobile number.",
				"INVITE", inviteId));
	}

	/** The live account with this number, with the invite names it signed in with (a later profile name edit doesn't count). */
	private PhoneUser phoneUser(String phone) {
		return accounts.findByPhone(phone).map(u -> {
			List<String> names = new java.util.ArrayList<>(db.sql("select name from resident_invites where accepted_by = ?")
				.param(u.getId()).query(String.class).list());
			if (names.isEmpty() && u.getName() != null) {
				names.add(u.getName());
			}
			return new PhoneUser(u.getRole(), u.getOrgId(), names);
		}).orElse(null);
	}

	/** ADR-039: refuses an invite whose number belongs to someone else, before anything is saved. [occupantId]: re-invite of this tenant. */
	@Transactional(readOnly = true)
	public void requireFreeNumber(Tenant t, UUID occupantId, String name, String phone) {
		List<String> others = db.sql("""
				select i.name from resident_invites i join occupants o on o.id = i.occupant_id
				where i.org_id = ? and i.phone = ? and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null
				  and not (i.relation = 'PRIMARY' and i.occupant_id is not distinct from cast(? as uuid))""")
			.params(t.orgId(), phone, occupantId).query(String.class).list();
		Conflict c = phoneConflict(phoneUser(phone), t.orgId(), name, others);
		if (c != null) {
			throw inUse(c);
		}
	}

	/** ADR-039: a moved-out tenant's invites close with the move-out (inside its transaction; the trigger already unlinked the flats). */
	@EventListener
	void onMovedOut(OccupantService.MovedOut e) {
		for (UUID id : e.occupantIds()) {
			db.sql("update resident_invites set revoked_at = now() where org_id = ? and occupant_id = ? and revoked_at is null")
				.params(e.orgId(), id).update();
		}
	}

	private static String blankToNull(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}


}
