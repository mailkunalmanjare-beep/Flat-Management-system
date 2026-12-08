package com.flatapp.billing;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.format.TextStyle;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import com.flatapp.common.Money;

/**
 * Pure money rules for invoice lines (PRD §6.4 business rules). No database, so every rule is unit-tested.
 * <ul>
 * <li>ADR-040: no day maths. Each month the tenant lives in the flat on its due date pays the full rent and full monthly
 * charges. The move-in month is due on the move-in day when that is after the payment day.</li>
 * <li>FIXED = rate; PER_SQFT = rate × area; PER_UNIT needs units, so it is billed by hand (ad hoc) until meters (P3).</li>
 * <li>Each line is rounded half-up to paise; total = sum of lines.</li>
 * </ul>
 */
final class InvoiceCalculator {

	record ChargeRule(String chargeType, String calc, BigDecimal rate, String label, LocalDate activeFrom, LocalDate activeTo) {
	}

	record Line(String chargeType, String description, BigDecimal qty, BigDecimal rate, BigDecimal amount) {
	}

	private InvoiceCalculator() {
	}

	/** Due date of a month: the org's due day (1–28) of that month. */
	static LocalDate dueDate(YearMonth period, int dueDay) {
		return period.atDay(dueDay);
	}

	/** ADR-040: a lease's due date in a month: the payment day, or the move-in day when the tenant moves in after it. */
	static LocalDate dueFor(YearMonth period, int dueDay, LocalDate leaseStart) {
		LocalDate due = dueDate(period, dueDay);
		return leaseStart.isAfter(due) ? leaseStart : due;
	}

	/** Generation date = the lease's due date − lead days; it can fall in the previous month (PRD rule). */
	static LocalDate generationDate(YearMonth period, int dueDay, LocalDate leaseStart, int leadDays) {
		return dueFor(period, dueDay, leaseStart).minusDays(leadDays);
	}

	/**
	 * Months to bill at once for a new lease: this month and next (like the nightly job) whose generation date has come.
	 * None when the lease starts after today. The month must also overlap the lease ({@link #monthlyLines} checks that).
	 */
	static List<YearMonth> firstBillPeriods(LocalDate today, LocalDate leaseStart, int dueDay, int leadDays) {
		if (leaseStart.isAfter(today)) {
			return List.of();
		}
		List<YearMonth> out = new ArrayList<>();
		for (YearMonth p : List.of(YearMonth.from(today), YearMonth.from(today).plusMonths(1))) {
			if (!today.isBefore(generationDate(p, dueDay, leaseStart, leadDays))) {
				out.add(p);
			}
		}
		return out;
	}

	/**
	 * ADR-040: lines of one month for one lease, full amounts. Empty when the tenant doesn't live in the flat on that
	 * month's due date ({@link #dueFor}): before the move-in month, or after the lease end / move-out.
	 *
	 * @param leaseEnd last day of the lease (end date or move-out date), or null for open-ended
	 */
	static List<Line> monthlyLines(YearMonth period, int dueDay, LocalDate leaseStart, LocalDate leaseEnd, BigDecimal monthlyRent,
			BigDecimal areaSqft, List<ChargeRule> charges) {
		LocalDate due = dueFor(period, dueDay, leaseStart);
		if (YearMonth.from(leaseStart).isAfter(period) || (leaseEnd != null && due.isAfter(leaseEnd))) {
			return List.of();
		}
		LocalDate ps = period.atDay(1);
		LocalDate pe = period.atEndOfMonth();
		String when = month(period);
		List<Line> lines = new ArrayList<>();
		lines.add(line("RENT", "Rent " + when, monthlyRent));
		for (ChargeRule c : charges) {
			boolean active = !c.activeFrom().isAfter(pe) && (c.activeTo() == null || !c.activeTo().isBefore(ps));
			Line l = active ? chargeLine(c, areaSqft, when) : null;
			if (l != null) {
				lines.add(l);
			}
		}
		return lines.stream().filter(l -> l.amount().signum() > 0).toList();
	}

	/** One month of a monthly charge, full amount; null for PER_UNIT (billed by hand) or PER_SQFT without an area. */
	static Line chargeLine(ChargeRule c, BigDecimal areaSqft, String when) {
		if ("PER_UNIT".equals(c.calc())) {
			return null;
		}
		String name = c.label() == null || c.label().isBlank() ? label(c.chargeType()) : c.label();
		BigDecimal monthly = c.rate();
		if ("PER_SQFT".equals(c.calc())) {
			if (areaSqft == null) {
				return null; // no area on the flat: nothing to multiply; the flat form asks for it
			}
			monthly = c.rate().multiply(areaSqft);
			name += " (" + areaSqft.stripTrailingZeros().toPlainString() + " sq ft × " + c.rate().toPlainString() + ")";
		}
		return line(c.chargeType(), name + " " + when, monthly);
	}

	/** A line that the admin typed (ad hoc invoice, PER_UNIT): amount = qty × rate, half-up. */
	static Line manual(String chargeType, String description, BigDecimal qty, BigDecimal rate) {
		return new Line(chargeType, description.trim(), qty, Money.round(rate), Money.round(qty.multiply(rate)));
	}

	static BigDecimal total(List<Line> lines) {
		return lines.stream().map(Line::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
	}

	private static Line line(String type, String description, BigDecimal monthly) {
		return new Line(type, description, BigDecimal.ONE, Money.round(monthly), Money.round(monthly));
	}

	static String month(YearMonth p) {
		return p.getMonth().getDisplayName(TextStyle.SHORT, Locale.ENGLISH) + " " + p.getYear();
	}

	static String label(String chargeType) {
		return switch (chargeType) {
			case "MAINTENANCE" -> "Maintenance";
			case "WATER" -> "Water";
			case "ELECTRICITY" -> "Electricity";
			case "PARKING" -> "Parking";
			case "RENT" -> "Rent";
			case "LATE_FEE" -> "Late fee";
			default -> "Other";
		};
	}

}
