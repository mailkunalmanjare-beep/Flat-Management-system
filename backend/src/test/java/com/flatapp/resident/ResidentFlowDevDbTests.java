package com.flatapp.resident;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.persistence.EntityManager;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;

/**
 * Phase 2 end to end on the real schema: invite → resident signs in (join) → complaint + chat → lease request →
 * notice read → delete account. Runs only when DB_URL points at a dev database; everything rolls back.
 */
@SpringBootTest(properties = "spring.task.scheduling.enabled=false")
@EnabledIfEnvironmentVariable(named = "DB_URL", matches = ".+")
@Transactional
class ResidentFlowDevDbTests {

	@Autowired
	InviteService invites;

	@Autowired
	ResidentService residents;

	@Autowired
	JdbcClient db;

	@Autowired
	EntityManager em;

	@Test
	void invitedResidentJoinsAndUsesTheApp() {
		Map<String, Object> occ = db.sql("""
				select o.org_id, o.id, o.flat_id from occupants o join leases l on l.occupant_id = o.id and l.status = 'ACTIVE'
				where o.status = 'ACTIVE' and o.deleted_at is null and o.user_id is null limit 1""").query().singleRow();
		UUID org = (UUID) occ.get("org_id"), occupantId = (UUID) occ.get("id"), flatId = (UUID) occ.get("flat_id");
		UUID owner = db.sql("select id from users where org_id = ? and role = 'OWNER_ADMIN' limit 1").param(org).query(UUID.class).single();
		Tenant admin = new Tenant(org, owner, "OWNER_ADMIN");
		String email = "resident-test-" + UUID.randomUUID() + "@example.com";
		String phone = "+9198" + String.format("%08d", (int) (Math.random() * 100_000_000));

		// P2-RES-01 / ADR-033: invite by name (case-sensitive) + mobile → a PIN; only its hash is stored
		var link = invites.invite(admin, occupantId, "Priya Shah", phone);
		assertThat(link.pin()).matches("[0-9]{4}");
		assertThat(db.sql("select pin_hash from resident_invite_pins where invite_id = ?").param(link.id()).query(String.class).single())
			.doesNotContain(link.pin());

		// wrong case, wrong PIN, unknown number: the same answer
		String wrongPin = link.pin().equals("0000") ? "1111" : "0000";
		for (var bad : List.of(List.of("priya shah", phone, link.pin()), List.of("Priya Shah", phone, wrongPin),
				List.of("Priya Shah", "+919999999999", link.pin()))) {
			assertThatThrownBy(() -> invites.check(bad.get(0), bad.get(1), bad.get(2)))
				.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("WRONG_LOGIN"));
		}
		var mine = invites.check("  Priya   Shah ", phone, link.pin());
		assertThat(mine).hasSize(1);

		// P2-RES-02 AC: a login nobody invited is told to ask the owner
		UUID stranger = newAuthUser("nobody-" + UUID.randomUUID() + "@example.com");
		assertThatThrownBy(() -> invites.join(jwt(stranger, "nobody@example.com")))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("NO_INVITE"));

		// sign-in links the user to the flat (the Supabase session part needs the live Auth API)
		UUID user = newAuthUser(email);
		invites.link(user, "Priya Shah", phone, mine);
		em.flush(); // JPA writes (occupant link, user) become visible to the SQL checks below
		assertThat(invites.join(jwt(user, email)).flats()).isEqualTo(1);
		assertThat(db.sql("select user_id from occupants where id = ?").param(occupantId).query(UUID.class).single()).isEqualTo(user);
		assertThat(db.sql("select role from users where id = ?").param(user).query(String.class).single()).isEqualTo("RESIDENT");

		Tenant me = new Tenant(org, user, "RESIDENT");
		// KYC: own details + Aadhaar (last 4 only); a second Aadhaar replaces the first
		residents.updateProfile(me, flatId, new com.flatapp.occupant.OccupantService.ResidentProfile("Priya Shah", "+919812345678",
				email, "12 MG Road, Nashik", "Engineer", 2, "Ravi", "+919876543210", LocalDate.of(1994, 3, 2), "F", "Gangapur Road", "PV-2026-118"));
		residents.uploadDocument(me, flatId, "AADHAAR", "documents/" + org + "/a1.pdf", "a1.pdf", "1234");
		residents.uploadDocument(me, flatId, "AADHAAR", "documents/" + org + "/a2.pdf", "a2.pdf", "5678");
		em.flush();
		assertThat(db.sql("select occupation from occupants where id = ? and profile_submitted_at is not null").param(occupantId)
			.query(String.class).single()).isEqualTo("Engineer");
		assertThat(db.sql("select id_last4 from occupant_documents where occupant_id = ? and doc_type = 'AADHAAR' and deleted_at is null")
			.param(occupantId).query(String.class).list()).containsExactly("5678");

		// P2-RCM-01/02: raise a complaint and chat on it
		UUID complaint = residents.raiseComplaint(me, flatId, "PLUMBING", "Kitchen tap leaking", "Drips all night", "Sat 10-12", List.of());
		residents.comment(me, complaint, "Still leaking", List.of());
		em.flush();
		assertThat(db.sql("select count(*) from complaint_comments where complaint_id = ? and not internal").param(complaint)
			.query(Integer.class).single()).isEqualTo(1);
		// another flat's id is a 404
		assertThatThrownBy(() -> residents.raiseComplaint(me, UUID.randomUUID(), "OTHER", "x", null, null, List.of()))
			.isInstanceOf(ApiException.class);

		// P2-RNT-05: one open lease request at a time
		residents.requestLeaseChange(me, flatId, "RENEW", LocalDate.now().plusMonths(6), "Want 11 more months");
		assertThatThrownBy(() -> residents.requestLeaseChange(me, flatId, "VACATE", LocalDate.now().plusMonths(1), null))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("REQUEST_PENDING"));
		UUID request = db.sql("select id from lease_requests where requested_by = ?").param(user).query(UUID.class).single();
		residents.decideLeaseRequest(admin, request, true, "OK, new agreement next week");
		assertThat(db.sql("select count(*) from notifications where user_id = ? and type = 'LEASE'").param(user)
			.query(Integer.class).single()).as("resident is told about the decision").isEqualTo(1);

		// P2-RNT-03: mark all read
		residents.markNotificationsRead(user, null);
		assertThat(db.sql("select count(*) from notifications where user_id = ? and read_at is null").param(user)
			.query(Integer.class).single()).isZero();

		// P2-RNT-07: delete account → no flats, user inactive
		residents.deleteAccount(me);
		em.flush();
		assertThat(db.sql("select count(*) from user_flats where user_id = ?").param(user).query(Integer.class).single()).isZero();
		assertThat(db.sql("select active from users where id = ?").param(user).query(Boolean.class).single()).isFalse();
	}

	private UUID newAuthUser(String email) {
		UUID id = UUID.randomUUID();
		db.sql("insert into auth.users (id, email) values (?, ?)").params(id, email).update();
		return id;
	}

	private static Jwt jwt(UUID user, String email) {
		return Jwt.withTokenValue("t").header("alg", "none").subject(user.toString()).claim("email", email)
			.issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(60)).build();
	}

}
