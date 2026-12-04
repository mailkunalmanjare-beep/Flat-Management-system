package com.flatapp.complaint;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ComplaintFlowTests {

	@Test
	void prdStatusFlow() {
		// P1-CMP-02: OPEN → IN_PROGRESS → RESOLVED → CLOSED; RESOLVED can be REOPENED
		assertThat(ComplaintService.FLOW.get("OPEN")).contains("IN_PROGRESS");
		assertThat(ComplaintService.FLOW.get("IN_PROGRESS")).contains("RESOLVED");
		assertThat(ComplaintService.FLOW.get("RESOLVED")).contains("CLOSED", "REOPENED");
		assertThat(ComplaintService.FLOW.get("CLOSED")).isEmpty();
		assertThat(ComplaintService.FLOW.get("IN_PROGRESS")).doesNotContain("OPEN", "REOPENED");
	}

}
