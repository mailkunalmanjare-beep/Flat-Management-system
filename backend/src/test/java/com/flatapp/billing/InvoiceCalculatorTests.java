package com.flatapp.billing;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.billing.InvoiceCalculator.ChargeRule;

class InvoiceCalculatorTests {

	static final BigDecimal RENT = new BigDecimal("15000");

	@Test
	void prdExampleFirstMonthProRatedByDays() {
		// PRD P1-BILL AC: lease starts on the 20th of a 30-day month, ₹15,000 rent → 11 days → ₹5,500.00
		var lines = InvoiceCalculator.monthlyLines(YearMonth.of(2026, 11), LocalDate.of(2026, 11, 20), null, RENT, null, List.of());

		assertThat(lines).hasSize(1);
		assertThat(lines.get(0).amount()).isEqualByComparingTo("5500.00");
		assertThat(lines.get(0).description()).isEqualTo("Rent 20–30 Nov 2026 (11 days)");
	}

	@Test
	void fullMonthWithChargesRoundedPerLine() {
		var charges = List.of(
				new ChargeRule("MAINTENANCE", "PER_SQFT", new BigDecimal("2.35"), null, LocalDate.of(2026, 1, 1), null),
				new ChargeRule("PARKING", "FIXED", new BigDecimal("500"), "Car parking", LocalDate.of(2026, 1, 1), null),
				new ChargeRule("WATER", "PER_UNIT", new BigDecimal("12"), null, LocalDate.of(2026, 1, 1), null),
				new ChargeRule("OTHER", "FIXED", new BigDecimal("100"), "Old", LocalDate.of(2025, 1, 1), LocalDate.of(2025, 12, 31)));

		var lines = InvoiceCalculator.monthlyLines(YearMonth.of(2026, 12), LocalDate.of(2026, 1, 1), null, RENT,
				new BigDecimal("955"), charges);

		// 955 × 2.35 = 2244.25; PER_UNIT and the expired charge are not billed
		assertThat(lines).extracting(InvoiceCalculator.Line::amount)
			.usingElementComparator(BigDecimal::compareTo)
			.containsExactly(new BigDecimal("15000.00"), new BigDecimal("2244.25"), new BigDecimal("500.00"));
		assertThat(InvoiceCalculator.total(lines)).isEqualByComparingTo("17744.25");
	}

	@Test
	void leaseEndingMidMonthIsProRated() {
		var lines = InvoiceCalculator.monthlyLines(YearMonth.of(2027, 2), LocalDate.of(2026, 1, 1), LocalDate.of(2027, 2, 14),
				new BigDecimal("10000"), null, List.of());
		assertThat(lines.get(0).amount()).isEqualByComparingTo("5000.00"); // 14 of 28 days
	}

	@Test
	void leaseNotActiveInMonthGivesNothing() {
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2026, 10), LocalDate.of(2026, 11, 1), null, RENT, null, List.of()))
			.isEmpty();
	}

	@Test
	void generationDateCanFallInPreviousMonth() {
		// PRD: due 5 Jan, lead 5 → generated 31 Dec
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2027, 1), 5, 5)).isEqualTo(LocalDate.of(2026, 12, 31));
	}

	@Test
	void generationDateFollowsEachLeasePaymentDay() {
		// due 10th, lead 5 → generated from the 5th; due 28th, lead 3 → from the 25th
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2026, 12), 10, 5)).isEqualTo(LocalDate.of(2026, 12, 5));
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2026, 12), 28, 3)).isEqualTo(LocalDate.of(2026, 12, 25));
	}

	/** Status is computed from a fixed "today": OVERDUE starts the day after due date + grace. */
	@Test
	void unpaidTurnsOverdueExactlyAfterDueDatePlusGrace() {
		Invoice inv = bill("15400.00", "0.00");
		inv.refreshStatus(LocalDate.of(2026, 12, 8)); // due 5th + 3 grace = 8th: still UNPAID
		assertThat(inv.status).isEqualTo("UNPAID");
		inv.refreshStatus(LocalDate.of(2026, 12, 9));
		assertThat(inv.status).isEqualTo("OVERDUE");
	}

	@Test
	void partPaymentLeavesPartialWithTheRightBalance() {
		Invoice inv = bill("15400.00", "5000.50");
		inv.refreshStatus(LocalDate.of(2026, 12, 6));
		assertThat(inv.status).isEqualTo("PARTIAL");
		assertThat(inv.info().balance()).isEqualByComparingTo("10399.50");
		inv.amountPaid = new BigDecimal("15400.00");
		inv.refreshStatus(LocalDate.of(2027, 1, 30));
		assertThat(inv.status).as("balance 0 is PAID even after the due date").isEqualTo("PAID");
	}

	private static Invoice bill(String total, String paid) {
		Invoice inv = new Invoice(UUID.randomUUID(), UUID.randomUUID(), "MONTHLY", "INV/1", null);
		inv.dueDate = LocalDate.of(2026, 12, 5);
		inv.graceDays = 3;
		inv.total = new BigDecimal(total);
		inv.amountPaid = new BigDecimal(paid);
		return inv;
	}

	@Test
	void manualLineIsQtyTimesRateHalfUp() {
		assertThat(InvoiceCalculator.manual("WATER", "Water 125 units", new BigDecimal("125"), new BigDecimal("0.333")).amount())
			.isEqualByComparingTo("41.63");
	}

}
