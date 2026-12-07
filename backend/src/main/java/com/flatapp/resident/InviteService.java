package com.flatapp.resident;

import java.security.SecureRandom;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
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
 * Resident onboarding (P2-RES-01..05, P2-ADM-01, ADR-033). The admin invites a tenant with their full name and
 * mobile number and gets a 4-digit PIN to give them; the resident signs in with name (case-sensitive) + mobile + PIN
 * ({@link #login}). Invites last until revoked or move-out. Only the PIN's BCrypt hash is stored.
 */
@Service
public class InviteService {

	/** {@code pin} is shown once to the admin (or the main tenant) to pass on; it is not stored. */
	public record InviteLink(UUID id, String appUrl, String pin) {
	}

	public record Joined(int flats) {
	}

	/** An invite that may sign in with this mobile number. */
	record Candidate(UUID id, UUID orgId, UUID occupantId, UUID flatId, String relation, String name, String pinHash,
			boolean locked, boolean lockedForGood) {
	}

	static final ApiException WRONG = new ApiException(HttpStatus.UNAUTHORIZED, "WRONG_LOGIN",
			"Name, mobile number or PIN is not right. Type your name exactly as your owner saved it.");

	private static final BCryptPasswordEncoder BCRYPT = new BCryptPasswordEncoder();
	private static final SecureRandom RANDOM = new SecureRandom();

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
	 * and their mobile number. One live invite per occupant; returns the new PIN.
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
		db.sql("update resident_invites set revoked_at = now() where org_id = ? and occupant_id = ? and relation = 'PRIMARY' and revoked_at is null")
			.params(t.orgId(), occupantId).update();
		db.sql("delete from user_flats where occupant_id = ? and org_id = ? and relation = 'PRIMARY'").params(occupantId, t.orgId()).update();
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, phone, created_by)
				values (?, ?, ?, 'PRIMARY', ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, o.flatId(), who, mobile, t.userId())
			.query(UUID.class).single();
		String pin = setPin(t.orgId(), id);
		send(t.orgId(), id, o.flatId(), who, mobile, pin);
		return new InviteLink(id, appUrl, pin);
	}

	/** P2-RES-05: a new PIN (the old one stops working), the lock cleared and the message again. */
	@Transactional
	public InviteLink resetPin(Tenant t, UUID id) {
		var row = db.sql("""
				update resident_invites set failed_logins = 0, locked_until = null, sent_count = sent_count + 1,
				  revoked_at = null, updated_at = now()
				where id = ? and org_id = ? returning flat_id, name, phone""")
			.params(id, t.orgId()).query().listOfRows();
		if (row.isEmpty()) {
			throw ApiException.notFound("Invite");
		}
		String pin = setPin(t.orgId(), id);
		Map<String, Object> r = row.get(0);
		send(t.orgId(), id, (UUID) r.get("flat_id"), (String) r.get("name"), (String) r.get("phone"), pin);
		return new InviteLink(id, appUrl, pin);
	}

	/**
	 * ADR-033: name (case-sensitive, spaces ignored) + mobile + PIN. Links the resident to the invite's flat, creating
	 * their account on first sign-in, and returns a Supabase session. Every wrong answer gets the same message; 5 wrong
	 * tries in a row lock the number for 15 minutes, 20 lock it until the owner resets the PIN.
	 */
	public ResidentLogin.Session login(String name, String phone, String pin) {
		login.requireConfigured();
		List<Candidate> mine = check(name, phone, pin);
		UUID org = mine.get(0).orgId();
		UUID userId = accounts.findByPhone(phone).map(u -> {
			if (!"RESIDENT".equals(u.getRole()) || !org.equals(u.getOrgId())) {
				throw new ApiException(HttpStatus.CONFLICT, "OTHER_ACCOUNT", "This mobile number is used by another account. Ask your owner.");
			}
			return u.getId();
		}).orElseGet(login::create);
		tx.executeWithoutResult(s -> link(userId, normalizeName(name), phone, mine));
		return login.signIn(userId);
	}

	/** The invites (one organization) this name + mobile + PIN opens; counts and locks wrong tries. No network calls. */
	List<Candidate> check(String name, String phone, String pin) {
		String who = normalizeName(name);
		List<Candidate> all = db.sql("""
				select i.id, i.org_id, i.occupant_id, i.flat_id, i.relation, i.name, p.pin_hash,
				       coalesce(i.locked_until > now(), false) as locked, coalesce(i.locked_until = 'infinity', false) as locked_for_good
				from resident_invites i join resident_invite_pins p on p.invite_id = i.id join occupants o on o.id = i.occupant_id
				where i.phone = ? and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null""")
			.param(phone).query(Candidate.class).list();
		if (all.stream().anyMatch(Candidate::lockedForGood)) {
			throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "PIN_LOCKED", "Too many wrong tries. Ask your owner for a new PIN.");
		}
		if (all.stream().anyMatch(Candidate::locked)) {
			throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_TRIES", "Too many wrong tries. Try again in 15 minutes.");
		}
		List<Candidate> ok = all.stream().filter(c -> who.equals(normalizeName(c.name())) && BCRYPT.matches(pin, c.pinHash())).toList();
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
				where phone = ? and revoked_at is null and id in (select invite_id from resident_invite_pins) returning failed_logins""")
			.param(phone).query(Integer.class).list().stream().max(Integer::compare).orElse(0);
		String lock = lockFor(n);
		if (lock != null) {
			db.sql("update resident_invites set locked_until = " + lock
					+ " where phone = ? and revoked_at is null and id in (select invite_id from resident_invite_pins)")
				.param(phone).update();
		}
	}

	/** SQL for the lock after the nth wrong try in a row: the 20th → until a PIN reset, every 5th → 15 minutes. */
	static String lockFor(int wrongInARow) {
		if (wrongInARow >= 20) {
			return "'infinity'";
		}
		return wrongInARow > 0 && wrongInARow % 5 == 0 ? "now() + interval '15 minutes'" : null;
	}

	/** "  Rahul   Sharma " → "Rahul Sharma": spaces don't matter, capitals do. */
	static String normalizeName(String name) {
		return name == null ? "" : name.trim().replaceAll("\\s+", " ");
	}

	/** A new PIN for the invite; only its hash is kept, in a table no app user can read. */
	private String setPin(UUID orgId, UUID inviteId) {
		String pin = newPin();
		db.sql("""
				insert into resident_invite_pins (invite_id, org_id, pin_hash) values (?, ?, ?)
				on conflict (invite_id) do update set pin_hash = excluded.pin_hash, created_at = now()""")
			.params(inviteId, orgId, BCRYPT.encode(pin)).update();
		return pin;
	}

	static String newPin() {
		return String.format("%04d", RANDOM.nextInt(10_000));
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

	/** P2-RES-04: the main tenant of a flat adds a family member (name + mobile), who signs in the same way with their own PIN. */
	@Transactional
	public InviteLink addFamily(Tenant t, UUID flatId, String name, String familyRelation, String phone) {
		UUID occupantId = primaryOccupant(t, flatId);
		String who = normalizeName(name);
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, family_relation, phone, created_by)
				values (?, ?, ?, 'FAMILY', ?, ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, flatId, who, blankToNull(familyRelation), phone, t.userId())
			.query(UUID.class).single();
		String pin = setPin(t.orgId(), id);
		send(t.orgId(), id, flatId, who, phone, pin);
		return new InviteLink(id, appUrl, pin);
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

	/** SMS with the PIN (SMS Gateway, ADR-031); the admin can also share it by WhatsApp. */
	private void send(UUID orgId, UUID inviteId, UUID flatId, String name, String phone, String pin) {
		if (phone == null) {
			return;
		}
		String flat = properties.flatInfo(orgId, flatId).label();
		notifications.sendAuto(orgId, new NotificationService.Message("SMS", phone, "RESIDENT_INVITE",
				"Hello " + name + ", you are invited to the resident app for flat " + flat + ": " + appUrl
						+ " Sign in with your name, this mobile number and PIN " + pin + ".",
				"INVITE", inviteId));
	}

	private static String blankToNull(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}


}
