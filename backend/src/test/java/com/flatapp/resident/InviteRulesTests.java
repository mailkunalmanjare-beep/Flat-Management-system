package com.flatapp.resident;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** ADR-034 rules: names keep their capitals, wrong tries lock the number. */
class InviteRulesTests {

	@Test
	void namesIgnoreSpacesButNotCapitals() {
		assertThat(InviteService.normalizeName("  Rahul   Sharma ")).isEqualTo("Rahul Sharma");
		assertThat(InviteService.normalizeName("rahul sharma")).isNotEqualTo(InviteService.normalizeName("Rahul Sharma"));
		assertThat(InviteService.normalizeName(null)).isEmpty();
	}

	@Test
	void everyFifthWrongTryLocksFor15Minutes() {
		assertThat(InviteService.lockFor(1)).isNull();
		assertThat(InviteService.lockFor(4)).isNull();
		assertThat(InviteService.lockFor(5)).contains("15 minutes");
		assertThat(InviteService.lockFor(6)).isNull();
		assertThat(InviteService.lockFor(10)).contains("15 minutes");
		assertThat(InviteService.lockFor(20)).contains("15 minutes");
		assertThat(InviteService.lockFor(23)).isNull();
	}

	static final java.util.UUID ORG = java.util.UUID.randomUUID(), OTHER = java.util.UUID.randomUUID();

	static String conflict(InviteService.PhoneUser u, String name, String... openInvites) {
		var c = InviteService.phoneConflict(u, ORG, name, java.util.List.of(openInvites));
		return c == null ? null : c.code() + (c.otherName() == null ? "" : ":" + c.otherName());
	}

	/** ADR-039: one mobile number = one person's account. */
	@Test
	void aNumberBelongsToOnePerson() {
		var ganesh = new InviteService.PhoneUser("RESIDENT", ORG, java.util.List.of("Ganesh Dhadke"));
		assertThat(conflict(null, "Rahul")).isNull();
		assertThat(conflict(ganesh, "Ganesh Dhadke")).isNull();
		assertThat(conflict(ganesh, "  ganesh   dhadke ")).as("same person, other capitals").isNull();
		assertThat(conflict(ganesh, "xcv")).isEqualTo("SAME_NUMBER_OTHER_PERSON:Ganesh Dhadke");
		assertThat(conflict(new InviteService.PhoneUser("RESIDENT", OTHER, java.util.List.of("Ganesh")), "Ganesh")).isEqualTo("OTHER_OWNER");
		assertThat(conflict(new InviteService.PhoneUser("ADMIN", ORG, java.util.List.of()), "Ganesh")).isEqualTo("OWNER_NUMBER");
		assertThat(conflict(null, "Rahul", "rahul", "Priya")).isEqualTo("SAME_NUMBER_OTHER_PERSON:Priya");
		assertThat(conflict(null, "Rahul", "RAHUL")).isNull();
	}

	/** ADR-039: at sign-in, only the account's own person gets it (the takeover hole). */
	@Test
	void onlyTheAccountsPersonMayUseIt() {
		var ganesh = new InviteService.PhoneUser("RESIDENT", ORG, java.util.List.of("Ganesh Dhadke"));
		assertThat(InviteService.mayUse(null, "anyone")).isTrue();
		assertThat(InviteService.mayUse(ganesh, "Ganesh Dhadke")).isTrue();
		assertThat(InviteService.mayUse(ganesh, "xcv")).isFalse();
	}

}
