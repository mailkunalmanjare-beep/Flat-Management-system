package com.flatapp.notice;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;

import org.junit.jupiter.api.Test;

/** P1-NOT-04: a flat's own reminder days replace the organization's; without them the organization's apply. */
class ReminderDaysTests {

	@Test
	void flatDaysOverrideOrgDays() {
		var org = List.of(-3, 0, 3, 7);
		assertThat(NoticeService.reminderDays(org, null)).isEqualTo(org);
		assertThat(NoticeService.reminderDays(org, List.of())).isEqualTo(org);
		assertThat(NoticeService.reminderDays(org, List.of(-1, 5))).containsExactly(-1, 5).doesNotContain(3);
	}

}
