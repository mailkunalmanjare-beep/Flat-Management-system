package com.flatapp.resident;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.auth.AccountService;
import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.notification.NotificationService;
import com.flatapp.occupant.OccupantService;
import com.flatapp.property.PropertyService;

/**
 * Resident onboarding (P2-RES-01..05, P2-ADM-01). The admin invites an occupant by phone and/or email; the
 * resident signs in to the resident app (Google, email code, or phone OTP once Twilio is set up) and
 * {@link #join} matches their verified email/phone to the open invites (ADR-026). Invites are valid 7 days.
 */
@Service
public class InviteService {

	public record InviteLink(UUID id, String appUrl) {
	}

	public record Joined(int flats) {
	}

	record Pending(UUID id, UUID orgId, UUID occupantId, UUID flatId, String relation, String name) {
	}

	private final JdbcClient db;
	private final OccupantService occupants;
	private final AccountService accounts;
	private final PropertyService properties;
	private final NotificationService notifications;
	private final String appUrl;

	InviteService(JdbcClient db, OccupantService occupants, AccountService accounts, PropertyService properties,
			NotificationService notifications, @Value("${app.resident-app-url:http://localhost:5001}") String appUrl) {
		this.db = db;
		this.occupants = occupants;
		this.accounts = accounts;
		this.properties = properties;
		this.notifications = notifications;
		this.appUrl = appUrl;
	}

	/** P2-RES-01: invite the occupant (contact details default to the occupant's). One live invite per occupant. */
	@Transactional
	public InviteLink invite(Tenant t, UUID occupantId, String email, String phone) {
		var o = occupants.occupantInfo(t.orgId(), occupantId);
		if (!"ACTIVE".equals(o.status())) {
			throw new ApiException(HttpStatus.CONFLICT, "OCCUPANT_MOVED_OUT", "This tenant has moved out");
		}
		String mail = blankToNull(email != null ? email : o.email());
		String mobile = blankToNull(phone != null ? phone : o.phone());
		if (mail == null && mobile == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "CONTACT_REQUIRED", "Add a phone number or email for this tenant first", "phone");
		}
		db.sql("update resident_invites set revoked_at = now() where org_id = ? and occupant_id = ? and relation = 'PRIMARY' and accepted_at is null and revoked_at is null")
			.params(t.orgId(), occupantId).update();
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, email, phone, created_by)
				values (?, ?, ?, 'PRIMARY', ?, ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, o.flatId(), o.name(), mail == null ? null : mail.toLowerCase(), mobile, t.userId())
			.query(UUID.class).single();
		send(t.orgId(), id, o.flatId(), o.name(), mobile);
		return new InviteLink(id, appUrl);
	}

	/** P2-RES-05: another 7 days and the message again. */
	@Transactional
	public InviteLink resend(Tenant t, UUID id) {
		var row = db.sql("""
				update resident_invites set expires_at = now() + interval '7 days', sent_count = sent_count + 1, revoked_at = null
				where id = ? and org_id = ? and accepted_at is null returning flat_id, name, phone""")
			.params(id, t.orgId()).query().listOfRows();
		if (row.isEmpty()) {
			throw ApiException.notFound("Invite");
		}
		Map<String, Object> r = row.get(0);
		send(t.orgId(), id, (UUID) r.get("flat_id"), (String) r.get("name"), (String) r.get("phone"));
		return new InviteLink(id, appUrl);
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

	/**
	 * P2-RES-02/03: called by the resident app after every sign-in. Links the user to every open invite that
	 * matches their verified email or phone (same org), creating the RESIDENT user on the first one.
	 */
	@Transactional
	public Joined join(Jwt jwt) {
		UUID userId = UUID.fromString(jwt.getSubject());
		String email = blankToNull(jwt.getClaimAsString("email"));
		String phone = normalizePhone(jwt.getClaimAsString("phone"));
		var me = accounts.find(userId);
		List<Pending> open = db.sql("""
				select id, org_id, occupant_id, flat_id, relation, name from resident_invites
				where accepted_at is null and revoked_at is null and expires_at > now()
				  and ((cast(? as text) is not null and lower(email) = lower(cast(? as text))) or (cast(? as text) is not null and phone = cast(? as text)))
				order by created_at""")
			.params(email, email, phone, phone).query(Pending.class).list();
		if (me.isPresent()) {
			UUID org = me.get().getOrgId();
			open = open.stream().filter(p -> p.orgId().equals(org)).toList();
		}
		if (open.isEmpty()) {
			int linked = db.sql("select count(*) from user_flats where user_id = ?").param(userId).query(Integer.class).single();
			if (linked == 0) {
				throw new ApiException(HttpStatus.NOT_FOUND, "NO_INVITE", "Ask your owner for an invite");
			}
			return new Joined(linked);
		}
		UUID org = open.get(0).orgId();
		accounts.ensureResident(userId, org, open.get(0).name(), email, phone);
		for (Pending p : open.stream().filter(p -> p.orgId().equals(org)).toList()) {
			db.sql("""
					insert into user_flats (user_id, flat_id, org_id, occupant_id, relation, invite_id) values (?, ?, ?, ?, ?, ?)
					on conflict (user_id, flat_id) do nothing""")
				.params(userId, p.flatId(), org, p.occupantId(), p.relation(), p.id()).update();
			db.sql("update resident_invites set accepted_at = now(), accepted_by = ? where id = ?").params(userId, p.id()).update();
			if ("PRIMARY".equals(p.relation())) {
				occupants.linkUser(org, p.occupantId(), userId);
			}
		}
		return new Joined(db.sql("select count(*) from user_flats where user_id = ?").param(userId).query(Integer.class).single());
	}

	/** P2-RES-04: the main tenant of a flat invites a family member, who then signs in the same way. */
	@Transactional
	public UUID addFamily(Tenant t, UUID flatId, String name, String familyRelation, String email, String phone) {
		UUID occupantId = primaryOccupant(t, flatId);
		if (blankToNull(email) == null && blankToNull(phone) == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "CONTACT_REQUIRED", "Add a phone number or email", "phone");
		}
		UUID id = db.sql("""
				insert into resident_invites (org_id, occupant_id, flat_id, relation, name, family_relation, email, phone, created_by)
				values (?, ?, ?, 'FAMILY', ?, ?, ?, ?, ?) returning id""")
			.params(t.orgId(), occupantId, flatId, name.trim(), blankToNull(familyRelation),
					blankToNull(email) == null ? null : email.trim().toLowerCase(), blankToNull(phone), t.userId())
			.query(UUID.class).single();
		send(t.orgId(), id, flatId, name.trim(), blankToNull(phone));
		return id;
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

	/** SMS when there is a phone (sent by the queue once Twilio is set up); the admin can also share the link by WhatsApp. */
	private void send(UUID orgId, UUID inviteId, UUID flatId, String name, String phone) {
		if (phone == null) {
			return;
		}
		String flat = properties.flatInfo(orgId, flatId).label();
		notifications.sendAuto(orgId, new NotificationService.Message("SMS", phone, "RESIDENT_INVITE",
				"Hello " + name + ", you are invited to the resident app for flat " + flat + ". Sign in with this number: " + appUrl,
				"INVITE", inviteId));
	}

	/** Supabase sends phone claims without '+' ("919876543210"); invites store E.164. */
	static String normalizePhone(String phone) {
		String p = blankToNull(phone);
		return p == null ? null : p.startsWith("+") ? p : "+" + p;
	}

	private static String blankToNull(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}


}
