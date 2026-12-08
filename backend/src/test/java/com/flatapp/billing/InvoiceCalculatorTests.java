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

	/** ADR-040: owner's example: rent ₹3,000, payment day 5, moves in on 8 Dec → the full ₹3,000, due 8 Dec, then the 5th. */
	@Test
	void moveInMonthIsTheFullRentDueOnTheMoveInDay() {
		LocalDate in = LocalDate.of(2026, 12, 8);
		var dec = InvoiceCalculator.monthlyLines(YearMonth.of(2026, 12), 5, in, null, new BigDecimal("3000"), null, List.of());
		assertThat(dec).hasSize(1);
		assertThat(dec.get(0).amount()).isEqualByComparingTo("3000.00");
		assertThat(dec.get(0).qty()).isEqualByComparingTo("1");
		assertThat(dec.get(0).description()).isEqualTo("Rent Dec 2026");
		assertThat(InvoiceCalculator.dueFor(YearMonth.of(2026, 12), 5, in)).isEqualTo(in);
		assertThat(InvoiceCalculator.dueFor(YearMonth.of(2027, 1), 5, in)).isEqualTo(LocalDate.of(2027, 1, 5));
		// moving in before the payment day: due on the payment day
		assertThat(InvoiceCalculator.dueFor(YearMonth.of(2026, 12), 5, LocalDate.of(2026, 12, 2))).isEqualTo(LocalDate.of(2026, 12, 5));
	}

	@Test
	void fullMonthWithChargesRoundedPerLine() {
		var charges = List.of(
				new ChargeRule("MAINTENANCE", "PER_SQFT", new BigDecimal("2.35"), null, LocalDate.of(2026, 1, 1), null),
				new ChargeRule("PARKING", "FIXED", new BigDecimal("500"), "Car parking", LocalDate.of(2026, 1, 1), null),
				new ChargeRule("WATER", "PER_UNIT", new BigDecimal("12"), null, LocalDate.of(2026, 1, 1), null),
				new ChargeRule("OTHER", "FIXED", new BigDecimal("100"), "Old", LocalDate.of(2025, 1, 1), LocalDate.of(2025, 12, 31)));

		var lines = InvoiceCalculator.monthlyLines(YearMonth.of(2026, 12), 5, LocalDate.of(2026, 1, 1), null, RENT,
				new BigDecimal("955"), charges);

		// 955 × 2.35 = 2244.25; PER_UNIT and the expired charge are not billed
		assertThat(lines).extracting(InvoiceCalculator.Line::amount)
			.usingElementComparator(BigDecimal::compareTo)
			.containsExactly(new BigDecimal("15000.00"), new BigDecimal("2244.25"), new BigDecimal("500.00"));
		assertThat(InvoiceCalculator.total(lines)).isEqualByComparingTo("17744.25");
	}

	/** ADR-040: a month is billed in full when the tenant still lives there on its due date, else not at all. */
	@Test
	void lastMonthIsFullOrNothingByTheDueDate() {
		var start = LocalDate.of(2026, 1, 1);
		var rent = new BigDecimal("10000");
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2027, 2), 5, start, LocalDate.of(2027, 2, 14), rent, null, List.of())
			.get(0).amount()).isEqualByComparingTo("10000.00");
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2027, 2), 15, start, LocalDate.of(2027, 2, 14), rent, null, List.of()))
			.isEmpty();
		// lease 8–24 Dec, paid on the 5th: December only
		var in = LocalDate.of(2026, 12, 8);
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2026, 12), 5, in, LocalDate.of(2026, 12, 24), rent, null, List.of())).hasSize(1);
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2027, 1), 5, in, LocalDate.of(2026, 12, 24), rent, null, List.of())).isEmpty();
	}

	@Test
	void leaseNotActiveInMonthGivesNothing() {
		assertThat(InvoiceCalculator.monthlyLines(YearMonth.of(2026, 10), 5, LocalDate.of(2026, 11, 1), null, RENT, null, List.of()))
			.isEmpty();
	}

	@Test
	void generationDateCanFallInPreviousMonth() {
		// PRD: due 5 Jan, lead 5 → generated 31 Dec
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2027, 1), 5, LocalDate.of(2026, 1, 1), 5)).isEqualTo(LocalDate.of(2026, 12, 31));
		// moving in on 28 Dec: December's bill is made 23 Dec, not before
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2026, 12), 5, LocalDate.of(2026, 12, 28), 5)).isEqualTo(LocalDate.of(2026, 12, 23));
	}
	@Test
	void generationDateFollowsEachLeasePaymentDay() {
		// due 10th, lead 5 → generated from the 5th; due 28th, lead 3 → from the 25th
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2026, 12), 10, LocalDate.of(2026, 1, 1), 5)).isEqualTo(LocalDate.of(2026, 12, 5));
		assertThat(InvoiceCalculator.generationDate(YearMonth.of(2026, 12), 28, LocalDate.of(2026, 1, 1), 3)).isEqualTo(LocalDate.of(2026, 12, 25));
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
