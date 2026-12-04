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

	AccountService(UserRepository users, OrganizationService organizations) {
		this.users = users;
		this.organizations = organizations;
	}

	/**
	 * Creates the organization (Free plan), its settings and the OWNER_ADMIN user in one transaction.
	 * The client must refresh its Supabase session afterwards so the token hook adds org_id / app_role.
	 */
	@Transactional
	public Organization onboard(UUID authUserId, String email, String name, String phone, String orgName,
			InvoiceDetails invoice) {
		if (users.existsById(authUserId)) {
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_ONBOARDED", "This account is already set up");
		}
		if (phone != null && users.existsByPhone(phone)) {
			throw new ApiException(HttpStatus.CONFLICT, "PHONE_TAKEN", "This phone number is used by another account",
					"phone");
		}
		Organization org = organizations.create(orgName, invoice);
		try {
			users.saveAndFlush(AppUser.owner(authUserId, org.getId(), name.trim(), email, phone));
		}
		catch (DataIntegrityViolationException e) {
			// Double submit or a race on the unique email/phone indexes: nothing is kept (rollback).
			throw new ApiException(HttpStatus.CONFLICT, "ALREADY_ONBOARDED", "This account is already set up");
		}
		return org;
	}

	@Transactional(readOnly = true)
	public Optional<AppUser> find(UUID authUserId) {
		return users.findById(authUserId).filter(AppUser::isActive);
	}

	@Transactional
	public AppUser updateProfile(UUID authUserId, String name, String phone) {
		AppUser user = find(authUserId)
			.orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOT_ONBOARDED", "Finish setting up your account first"));
		if (phone != null && !phone.equals(user.getPhone()) && users.existsByPhone(phone)) {
			throw new ApiException(HttpStatus.CONFLICT, "PHONE_TAKEN", "This phone number is used by another account",
					"phone");
		}
		user.updateProfile(name.trim(), phone);
		return user;
	}

}

interface UserRepository extends JpaRepository<AppUser, UUID> {

	boolean existsByPhone(String phone);

}
