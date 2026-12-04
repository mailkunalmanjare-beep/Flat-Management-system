package com.flatapp.auth;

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
		u.authMethod = "EMAIL";
		u.active = true;
		return u;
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

	public boolean isActive() {
		return active;
	}

}
