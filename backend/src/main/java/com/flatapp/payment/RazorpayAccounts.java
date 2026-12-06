package com.flatapp.payment;

import java.util.Optional;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;

import tools.jackson.databind.json.JsonMapper;

/**
 * ADR-030 / ADR-011: each organization connects its own Razorpay account. The key id sits in org_settings; the key secret
 * and webhook secret are one Vault secret (JSON), read and written only here through server-only SQL functions.
 */
@Component
class RazorpayAccounts {

	/** What Settings shows: never the secrets. */
	record Status(String keyId, boolean connected, String webhookPath) {
	}

	private final JdbcClient db;
	private final JsonMapper json;
	private final Razorpay razorpay;

	RazorpayAccounts(JdbcClient db, JsonMapper json, Razorpay razorpay) {
		this.db = db;
		this.json = json;
		this.razorpay = razorpay;
	}

	Optional<Razorpay.Keys> find(UUID orgId) {
		record Row(String keyId, String secret) {
		}
		return db.sql("select razorpay_key_id as key_id, public.fn_get_razorpay_secret(org_id) as secret from org_settings where org_id = ?")
			.param(orgId).query(Row.class).optional()
			.filter(r -> r.keyId() != null && r.secret() != null)
			.map(r -> {
				var s = json.readTree(r.secret());
				return new Razorpay.Keys(r.keyId(), s.path("key_secret").asString(), s.path("webhook_secret").asString());
			});
	}

	/** The org's keys, or 503 PAYMENTS_NOT_CONFIGURED: the resident app then offers UPI to the owner instead. */
	Razorpay.Keys require(UUID orgId) {
		return find(orgId).orElseThrow(() -> new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PAYMENTS_NOT_CONFIGURED",
				"Online payment is not set up by the owner yet. Pay by UPI instead."));
	}

	Status status(UUID orgId) {
		var k = find(orgId);
		return new Status(k.map(Razorpay.Keys::keyId).orElse(null), k.isPresent(), "/api/v1/webhooks/razorpay/" + orgId);
	}

	@Transactional
	Status save(UUID orgId, String keyId, String keySecret, String webhookSecret) {
		var keys = new Razorpay.Keys(keyId.trim(), keySecret.trim(), webhookSecret.trim());
		if (!razorpay.keysWork(keys)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_RAZORPAY_KEYS", "Razorpay did not accept this key id and secret", "keySecret");
		}
		String secret = json.createObjectNode().put("key_secret", keys.keySecret()).put("webhook_secret", keys.webhookSecret()).toString();
		db.sql("update org_settings set razorpay_key_id = ?, updated_at = now() where org_id = ?").params(keys.keyId(), orgId).update();
		db.sql("select public.fn_set_razorpay_secret(?, ?)").params(orgId, secret).query(UUID.class).single();
		return status(orgId);
	}

}
