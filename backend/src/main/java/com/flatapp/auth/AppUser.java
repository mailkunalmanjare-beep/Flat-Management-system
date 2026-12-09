package com.flatapp.auth;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/**
 * Table {@code users} (migration 0001). {@code id} is the Supabase {@code auth.users} id.
 * {@code role} is the business role that the token hook copies into the {@code app_role} claim.
 */
@Entity
@Table(name = "users")
public class AppUser {

	@Id
	private UUID id;

	@Column(name = "org_id")
	private UUID orgId;

	@Column(nullable = false)
	private String role;

	@Column(nullable = false)
	private String name;

	private String email;

	private String phone;

	@Column(name = "auth_method", nullable = false)
	private String authMethod;

	@Column(nullable = false)
	private boolean active;

	@Column(name = "deleted_at")
	private Instant deletedAt;

	protected AppUser() {
	}

	static AppUser owner(UUID id, UUID orgId, String name, String email, String phone) {
		AppUser u = new AppUser();
		u.id = id;
		u.orgId = orgId;
		u.role = "OWNER_ADMIN";
		u.name = name;
		u.email = email;
		u.phone = phone;
		u.authMethod = email != null ? "EMAIL" : "PHONE"; // phone sign-in (ADR-031) has no email
		u.active = true;
		return u;
	}

	/** P2-RES-02: an invited resident on first sign-in (Google / email gives EMAIL, phone OTP gives PHONE). */
	static AppUser resident(UUID id, UUID orgId, String name, String email, String phone) {
		AppUser u = new AppUser();
		u.id = id;
		u.orgId = orgId;
		u.role = "RESIDENT";
		u.name = name;
		u.email = email;
		u.phone = phone;
		u.authMethod = email != null ? "EMAIL" : "PHONE";
		u.active = true;
		return u;
	}

	/** P2-RNT-07: soft delete; a nightly job anonymises the row after 30 days (migration 0012). */
	void softDelete() {
		active = false;
		deletedAt = Instant.now();
	}

	void updateProfile(String name, String phone) {
		this.name = name;
		this.phone = phone;
	}

	public UUID getId() {
		return id;
	}

	public UUID getOrgId() {
		return orgId;
	}

	public String getRole() {
		return role;
	}

	public String getName() {
		return name;
	}

	public String getEmail() {
		return email;
	}

	public String getPhone() {
		return phone;
	}

	public java.time.Instant getDeletedAt() {
		return deletedAt;
	}

	public boolean isActive() {
		return active;
	}

}
