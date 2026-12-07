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

}
