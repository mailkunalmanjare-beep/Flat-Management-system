package com.flatapp.resident;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.HashSet;

import org.junit.jupiter.api.Test;

/** ADR-033 rules: names keep their capitals, PINs are 4 digits, wrong tries lock the number. */
class InviteRulesTests {

	@Test
	void namesIgnoreSpacesButNotCapitals() {
		assertThat(InviteService.normalizeName("  Rahul   Sharma ")).isEqualTo("Rahul Sharma");
		assertThat(InviteService.normalizeName("rahul sharma")).isNotEqualTo(InviteService.normalizeName("Rahul Sharma"));
		assertThat(InviteService.normalizeName(null)).isEmpty();
	}

	@Test
	void pinsAreFourDigitsAndVary() {
		var seen = new HashSet<String>();
		for (int i = 0; i < 200; i++) {
			String pin = InviteService.newPin();
			assertThat(pin).matches("[0-9]{4}");
			seen.add(pin);
		}
		assertThat(seen.size()).as("random, not fixed").isGreaterThan(150);
	}

	@Test
	void everyFifthWrongTryLocksFor15MinutesAndThe20thForGood() {
		assertThat(InviteService.lockFor(1)).isNull();
		assertThat(InviteService.lockFor(4)).isNull();
		assertThat(InviteService.lockFor(5)).contains("15 minutes");
		assertThat(InviteService.lockFor(6)).isNull();
		assertThat(InviteService.lockFor(10)).contains("15 minutes");
		assertThat(InviteService.lockFor(20)).isEqualTo("'infinity'");
		assertThat(InviteService.lockFor(23)).isEqualTo("'infinity'");
	}

}
