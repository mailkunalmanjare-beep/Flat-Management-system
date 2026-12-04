package com.flatapp.common;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Locale;

/** Money and calendar rules shared by billing, payments and PDFs (CLAUDE.md rule 5, conventions). */
public final class Money {

	public static final ZoneId IST = ZoneId.of("Asia/Kolkata");

	private Money() {
	}

	/** Every money line is rounded half-up to paise. */
	public static BigDecimal round(BigDecimal v) {
		return v.setScale(2, RoundingMode.HALF_UP);
	}

	public static LocalDate today() {
		return LocalDate.now(IST);
	}

	/** Indian financial year of a date, e.g. 2026-12-03 → "2026-27", 2027-03-31 → "2026-27". */
	public static String financialYear(LocalDate d) {
		int start = d.getMonthValue() >= 4 ? d.getYear() : d.getYear() - 1;
		return start + "-" + String.format("%02d", (start + 1) % 100);
	}

	/** "INV" + 2026-27 + 7 → "INV/2026-27/0007" (P1-BILL-06). */
	public static String documentNumber(String prefix, String fy, int n) {
		return prefix + "/" + fy + "/" + String.format("%04d", n);
	}

	/** ₹1,25,000.00 — Indian digit grouping (conventions). */
	public static String inr(BigDecimal v) {
		BigDecimal r = round(v);
		String sign = r.signum() < 0 ? "-" : "";
		String[] parts = r.abs().toPlainString().split("\\.");
		String whole = parts[0];
		if (whole.length() > 3) {
			String head = whole.substring(0, whole.length() - 3);
			StringBuilder sb = new StringBuilder();
			for (int i = 0; i < head.length(); i++) {
				if (i > 0 && (head.length() - i) % 2 == 0) {
					sb.append(',');
				}
				sb.append(head.charAt(i));
			}
			whole = sb + "," + whole.substring(whole.length() - 3);
		}
		return sign + "₹" + whole + "." + parts[1];
	}

	/** 05 Dec 2026 (uiux.md §3). */
	public static String date(LocalDate d) {
		return d == null ? "—" : String.format(Locale.ENGLISH, "%02d %s %d", d.getDayOfMonth(),
				d.getMonth().getDisplayName(java.time.format.TextStyle.SHORT, Locale.ENGLISH), d.getYear());
	}

}
