package com.flatapp.auth;

import java.util.Optional;
import java.util.UUID;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.platform.InvoiceDetails;
import com.flatapp.platform.Organization;
import com.flatapp.platform.OrganizationService;

/** Onboarding (P1-AUTH-04) and profile (P1-AUTH-05). */
@Service
public class AccountService {

	private final UserRepository users;
	private final OrganizationService organizations;
	private final OwnerInvites invites;

	AccountService(UserRepository users, OrganizationService organizations, OwnerInvites invites) {
		this.users = users;
		this.organizations = organizations;
		this.invites = invites;
	}

	/** P1-OPS-09: the open owner invite for this login (its verified email or mobile), if any. */
	@Transactional(readOnly = true)
	public Optional<OwnerInvites.Invite> invite(String loginEmail, String loginPhone) {
		return invites.open(loginEmail, loginPhone, false);
	}

	/**
	 * Creates the organization (on the invite's plan), its settings and the OWNER_ADMIN user in one transaction, and
	 * marks the invite used. Only for a login the operator invited (ADR-042). The client must refresh its Supabase
	 * session afterwards so the token hook adds org_id / app_role.
	 */
	@Transactional
	public Organization onboard(UUID authUserId, String email, String loginPhone, String name, String phone, String orgName,
			InvoiceDetails invoice) {
		if (users.existsById(authUserId)) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_ONBOARDED", "This account is already set up");
		}
		var invite = invites.open(email, loginPhone, true).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN,
				"INVITE_REQUIRED", "This website is by invitation only. Sign in with the email or mobile number your invite was sent to."));
		if (phone != null && users.findByPhoneAndDeletedAtIsNull(phone).isPresent()) {
			throw new ApiException(HttpStatus.CONFLICT, "PHONE_TAKEN",
					"This mobile number already has an account (for example as a tenant). Use a different number.", "phone");
		}
		Organization org = organizations.create(orgName, invoice);
		organizations.setPlan(org.getId(), invite.planCode(), invite.validTill());
		try {
			users.saveAndFlush(AppUser.owner(authUserId, org.getId(), name.trim(), email, phone));
		}
		catch (DataIntegrityViolationException e) {
			// Double submit or a race on the unique email/phone indexes: nothing is kept (rollback).
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_ONBOARDED", "This account is already set up");
		}
		invites.accept(invite.id(), authUserId, org.getId());
		return org;
	}

	/**
	 * P2-RES-02: first sign-in of an invited resident creates their RESIDENT user in the inviting org.
	 * A login that already belongs to an owner, a guard or another org is refused.
	 */
	@Transactional
	public void ensureResident(UUID authUserId, UUID orgId, String name, String email, String phone) {
		var existing = users.findById(authUserId);
		if (existing.isPresent()) {
			AppUser u = existing.get();
			if (!u.isActive() || !"RESIDENT".equals(u.getRole()) || !orgId.equals(u.getOrgId())) {
				throw new ApiException(HttpStatus.CONFLICT, "OTHER_ACCOUNT",
						"This login already belongs to another account. Sign in with a different Google account or email.");
			}
			return;
		}
		try {
			users.saveAndFlush(AppUser.resident(authUserId, orgId, name, email, phone));
		}
		catch (DataIntegrityViolationException e) {
			throw new ApiException(HttpStatus.CONFLICT, "OTHER_ACCOUNT", "This email or phone is already used by another account");
		}
	}

	/** P2-RNT-07. */
	@Transactional
	public void deleteAccount(UUID authUserId) {
		find(authUserId).ifPresent(AppUser::softDelete);
	}

	@Transactional(readOnly = true)
	public Optional<AppUser> find(UUID authUserId) {
		return users.findById(authUserId).filter(AppUser::isActive);
	}

	private final java.util.Map<UUID, java.time.Instant> activeUntil = new java.util.concurrent.ConcurrentHashMap<>();

	/**
	 * ADR-041: true for a login an operator disabled or removed (checked on every API call, so it works before the token
	 * expires). "Not disabled" answers are cached 60 s per instance. No users row yet (onboarding) = not disabled.
	 */
	public boolean isDisabled(UUID userId) {
		var until = activeUntil.get(userId);
		if (until != null && until.isAfter(java.time.Instant.now())) {
			return false;
		}
		boolean disabled = users.findById(userId).map(u -> !u.isActive() || u.getDeletedAt() != null).orElse(false);
		if (!disabled) {
			activeUntil.put(userId, java.time.Instant.now().plusSeconds(60));
		}
		return disabled;
	}

	/** Drops the cached answer after an operator changed the login. */
	public void forget(UUID userId) {
		activeUntil.remove(userId);
	}
	/** ADR-033: the live user with this mobile number (unique, users_phone_uq). */
	@Transactional(readOnly = true)
	public Optional<AppUser> findByPhone(String phone) {
		return users.findByPhoneAndDeletedAtIsNull(phone);
	}

	@Transactional
	public AppUser updateProfile(UUID authUserId, String name, String phone) {
		AppUser user = find(authUserId)
			.orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOT_ONBOARDED", "Finish setting up your account first"));
		if (phone != null && users.findByPhoneAndDeletedAtIsNull(phone).filter(u -> !u.getId().equals(authUserId)).isPresent()) {
			throw new ApiException(HttpStatus.CONFLICT, "PHONE_TAKEN",
					"This mobile number already has an account (for example as a tenant). Use a different number.", "phone");
		}
		user.updateProfile(name.trim(), phone);
		return user;
	}

}

interface UserRepository extends JpaRepository<AppUser, UUID> {

	java.util.Optional<AppUser> findByPhoneAndDeletedAtIsNull(String phone);

}
