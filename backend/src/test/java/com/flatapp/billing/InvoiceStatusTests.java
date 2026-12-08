package com.flatapp.billing;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.UUID;

import org.junit.jupiter.api.Test;

/** Bill status rules (P1-BILL-07, P1-PAY): grace, part payment, late payment, reversal; first-bill months. */
class InvoiceStatusTests {

	static final LocalDate DUE = LocalDate.of(2027, 1, 5);

	static Invoice bill(String total) {
		Invoice i = new Invoice(UUID.randomUUID(), UUID.randomUUID(), "MONTHLY", "INV-1", null);
		i.total = new BigDecimal(total);
		i.dueDate = DUE;
		i.graceDays = 3;
		return i;
	}

	@Test
	void dueDayPlusGraceIsNotOverdueTheNextDayIs() {
		Invoice i = bill("13500.00");
		i.refreshStatus(DUE.plusDays(3));
		assertThat(i.status).isEqualTo("UNPAID");
		i.refreshStatus(DUE.plusDays(4));
		assertThat(i.status).isEqualTo("OVERDUE");
	}

	@Test
	void partPaymentLatePaymentAndReversal() {
		Invoice i = bill("13500.00");
		i.amountPaid = new BigDecimal("5000.00");
		i.refreshStatus(DUE);
		assertThat(i.status).isEqualTo("PARTIAL");
		assertThat(i.balance()).isEqualByComparingTo("8500.00");

		i.refreshStatus(DUE.plusDays(10));
		assertThat(i.status).as("part paid after grace").isEqualTo("OVERDUE");

		i.amountPaid = new BigDecimal("13500.00"); // paid late: PAID (the tracker adds "late")
		i.refreshStatus(DUE.plusDays(10));
		assertThat(i.status).isEqualTo("PAID");

		i.amountPaid = new BigDecimal("5000.00"); // a payment reversed
		i.refreshStatus(DUE.plusDays(10));
		assertThat(i.status).isEqualTo("OVERDUE");
		assertThat(i.balance()).isEqualByComparingTo("8500.00");
	}

	@Test
	void firstBillOnlyForMonthsWhoseGenerationDateHasCome() {
		LocalDate today = LocalDate.of(2026, 12, 20);
		// started today, paid on the 5th, 5 lead days: December now (full rent, due today), January not before 31 Dec
		assertThat(InvoiceCalculator.firstBillPeriods(today, today, 5, 5)).containsExactly(YearMonth.of(2026, 12));
		assertThat(InvoiceCalculator.firstBillPeriods(LocalDate.of(2026, 12, 31), today, 5, 5))
			.containsExactly(YearMonth.of(2026, 12), YearMonth.of(2027, 1));
		// paid on the 25th, generation date 20 Dec has come
		assertThat(InvoiceCalculator.firstBillPeriods(today, LocalDate.of(2026, 12, 1), 25, 5)).containsExactly(YearMonth.of(2026, 12));
		// paid on the 28th with no lead days: not yet
		assertThat(InvoiceCalculator.firstBillPeriods(today, LocalDate.of(2026, 12, 1), 28, 0)).isEmpty();
		// starts in the future: no bill yet
		assertThat(InvoiceCalculator.firstBillPeriods(today, today.plusDays(1), 5, 5)).isEmpty();
	}

}
