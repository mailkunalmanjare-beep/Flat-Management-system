package com.flatapp.auth;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.never;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.platform.InvoiceDetails;
import com.flatapp.platform.Organization;
import com.flatapp.platform.OrganizationService;

/** ADR-047: any login can set up an organization (FREE plan); an invited one (ADR-042) starts on the invited plan. */
class OwnerInviteGateTests {

	final UserRepository users = mock(UserRepository.class);
	final OrganizationService orgs = mock(OrganizationService.class);
	final OwnerInvites invites = mock(OwnerInvites.class);
	final AccountService accounts = new AccountService(users, orgs, invites);
	final UUID me = UUID.randomUUID(), org = UUID.randomUUID(), inviteId = UUID.randomUUID();

	@Test
	void loginWithoutInviteGetsAnOrganizationOnTheFreePlan() {
		given(invites.open("x@test.local", null, true)).willReturn(Optional.empty());
		Organization o = mock(Organization.class);
		given(o.getId()).willReturn(org);
		given(orgs.create(any(), any())).willReturn(o);

		accounts.onboard(me, "x@test.local", null, "X", "+919876543210", "X Rentals", InvoiceDetails.DEFAULTS);

		verify(orgs).create("X Rentals", InvoiceDetails.DEFAULTS);
		verify(orgs, never()).setPlan(any(), any(), any());
		verify(invites, never()).accept(any(), any(), any());
	}

	@Test
	void invitedLoginGetsTheInvitedPlanAndUsesTheInvite() {
		LocalDate till = LocalDate.of(2027, 12, 31);
		given(invites.open(null, "919876543210", true)).willReturn(Optional.of(new OwnerInvites.Invite(inviteId, "Asha", "PRO", till)));
		Organization o = mock(Organization.class);
		given(o.getId()).willReturn(org);
		given(orgs.create(any(), any())).willReturn(o);

		accounts.onboard(me, null, "919876543210", "Asha", "+919876543210", "Sunrise", InvoiceDetails.DEFAULTS);

		verify(orgs).setPlan(org, "PRO", till);
		verify(invites).accept(inviteId, me, org);
	}

}
