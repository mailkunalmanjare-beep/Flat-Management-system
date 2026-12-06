package com.flatapp.billing;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.format.TextStyle;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import com.flatapp.common.Money;

/**
 * Pure money rules for invoice lines (PRD §6.4 business rules). No database, so every rule is unit-tested.
 * <ul>
 * <li>Rent and charges cover the days the lease is active inside the month; a part month is pro-rated by days.</li>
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

	/** Generation date = due date − lead days; it can fall in the previous month (PRD rule). */
	static LocalDate generationDate(YearMonth period, int dueDay, int leadDays) {
		return dueDate(period, dueDay).minusDays(leadDays);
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
			if (!today.isBefore(generationDate(p, dueDay, leadDays))) {
				out.add(p);
			}
		}
		return out;
	}

	/**
	 * Lines of one month for one lease. Empty when the lease is not active in that month.
	 *
	 * @param leaseEnd last day billed (lease end date or move-out date), or null for open-ended
	 */
	static List<Line> monthlyLines(YearMonth period, LocalDate leaseStart, LocalDate leaseEnd, BigDecimal monthlyRent,
			BigDecimal areaSqft, List<ChargeRule> charges) {
		LocalDate ps = period.atDay(1);
		LocalDate pe = period.atEndOfMonth();
		LocalDate from = leaseStart.isAfter(ps) ? leaseStart : ps;
		LocalDate to = leaseEnd != null && leaseEnd.isBefore(pe) ? leaseEnd : pe;
		if (from.isAfter(to)) {
			return List.of();
		}
		int days = (int) ChronoUnit.DAYS.between(from, to) + 1;
		int dim = period.lengthOfMonth();
		boolean full = days == dim;
		String when = full ? month(period) : range(from, to, days);

		List<Line> lines = new ArrayList<>();
		lines.add(line("RENT", "Rent " + when, monthlyRent, full, days, dim));
		for (ChargeRule c : charges) {
			boolean active = !c.activeFrom().isAfter(pe) && (c.activeTo() == null || !c.activeTo().isBefore(ps));
			if (!active || "PER_UNIT".equals(c.calc())) {
				continue;
			}
			BigDecimal monthly;
			String name = c.label() == null || c.label().isBlank() ? label(c.chargeType()) : c.label();
			if ("PER_SQFT".equals(c.calc())) {
				if (areaSqft == null) {
					continue; // no area on the flat: nothing to multiply; the flat form asks for it
				}
				monthly = c.rate().multiply(areaSqft);
				name += " (" + areaSqft.stripTrailingZeros().toPlainString() + " sq ft × " + c.rate().toPlainString() + ")";
			}
			else {
				monthly = c.rate();
			}
			lines.add(line(c.chargeType(), name + " " + when, monthly, full, days, dim));
		}
		return lines.stream().filter(l -> l.amount().signum() > 0).toList();
	}

	/** A line that the admin typed (ad hoc invoice, PER_UNIT): amount = qty × rate, half-up. */
	static Line manual(String chargeType, String description, BigDecimal qty, BigDecimal rate) {
		return new Line(chargeType, description.trim(), qty, Money.round(rate), Money.round(qty.multiply(rate)));
	}

	static BigDecimal total(List<Line> lines) {
		return lines.stream().map(Line::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
	}

	private static Line line(String type, String description, BigDecimal monthly, boolean full, int days, int dim) {
		if (full) {
			return new Line(type, description, BigDecimal.ONE, Money.round(monthly), Money.round(monthly));
		}
		// qty = fraction of the month, shown with 3 decimals; amount computed from days, not from the rounded qty
		BigDecimal qty = BigDecimal.valueOf(days).divide(BigDecimal.valueOf(dim), 3, RoundingMode.HALF_UP);
		BigDecimal amount = monthly.multiply(BigDecimal.valueOf(days)).divide(BigDecimal.valueOf(dim), 2, RoundingMode.HALF_UP);
		return new Line(type, description, qty, Money.round(monthly), amount);
	}

	static String month(YearMonth p) {
		return p.getMonth().getDisplayName(TextStyle.SHORT, Locale.ENGLISH) + " " + p.getYear();
	}

	private static String range(LocalDate from, LocalDate to, int days) {
		return from.getDayOfMonth() + "–" + to.getDayOfMonth() + " " + month(YearMonth.from(from)) + " (" + days
				+ (days == 1 ? " day)" : " days)");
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
