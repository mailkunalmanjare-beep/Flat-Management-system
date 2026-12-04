package com.flatapp.common;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;

import org.junit.jupiter.api.Test;

class MoneyTests {

	@Test
	void financialYearStartsInApril() {
		assertThat(Money.financialYear(LocalDate.of(2026, 12, 3))).isEqualTo("2026-27");
		assertThat(Money.financialYear(LocalDate.of(2027, 3, 31))).isEqualTo("2026-27");
		assertThat(Money.financialYear(LocalDate.of(2027, 4, 1))).isEqualTo("2027-28");
		assertThat(Money.financialYear(LocalDate.of(2099, 4, 1))).isEqualTo("2099-00");
	}

	@Test
	void documentNumberIsPadded() {
		assertThat(Money.documentNumber("INV", "2026-27", 1)).isEqualTo("INV/2026-27/0001");
	}

	@Test
	void indianGrouping() {
		assertThat(Money.inr(new BigDecimal("125000"))).isEqualTo("₹1,25,000.00");
		assertThat(Money.inr(new BigDecimal("2775550.5"))).isEqualTo("₹27,75,550.50");
		assertThat(Money.inr(new BigDecimal("999"))).isEqualTo("₹999.00");
		assertThat(Money.inr(new BigDecimal("-1500"))).isEqualTo("-₹1,500.00");
	}

	@Test
	void roundsHalfUp() {
		assertThat(Money.round(new BigDecimal("10.005"))).isEqualByComparingTo("10.01");
	}

	@Test
	void pdfBuilds() {
		byte[] pdf = Pdf.build(p -> p.title("Invoice").table(java.util.List.of("A", "B"),
				java.util.List.of(java.util.List.of("x", "1"), java.util.List.of("=Total", "1")), new float[] { 3, 1 }, 1));
		assertThat(new String(pdf, 0, 4)).isEqualTo("%PDF");
	}

}
