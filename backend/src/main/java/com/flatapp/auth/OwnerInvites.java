package com.flatapp.auth;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

import com.flatapp.notification.SmsGateway;

/**
 * P1-OPS-09 / ADR-042: the open invite for a login. Matched on the login's own verified email or mobile (JWT claims),
 * never on what the person types, so nobody gets in by typing an invited number.
 */
@Component
class OwnerInvites {

	record Invite(UUID id, String name, String planCode, LocalDate validTill) {
	}

	private final JdbcClient jdbc;

	OwnerInvites(JdbcClient jdbc) {
		this.jdbc = jdbc;
	}

	Optional<Invite> open(String email, String phone, boolean lock) {
		String e = email == null || email.isBlank() ? null : email.trim().toLowerCase();
		String p = SmsGateway.e164(phone);
		if (e == null && p == null) {
			return Optional.empty();
		}
		return jdbc.sql("""
				select id, name, plan_code, plan_valid_till from owner_invites
				 where accepted_at is null and revoked_at is null and (email = ? or phone = ?)
				 order by created_at limit 1""" + (lock ? " for update" : ""))
			.params(e, p)
			.query((rs, i) -> new Invite(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
					rs.getObject(4, LocalDate.class)))
			.optional();
	}

	void accept(UUID inviteId, UUID userId, UUID orgId) {
		jdbc.sql("update owner_invites set accepted_at = now(), accepted_by = ?, org_id = ? where id = ?")
			.params(userId, orgId, inviteId)
			.update();
	}

}
