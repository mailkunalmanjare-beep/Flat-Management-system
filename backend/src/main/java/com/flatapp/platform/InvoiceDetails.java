package com.flatapp.platform;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** Invoice settings of an organization; limits match the {@code org_settings} checks. Onboarding no longer asks for them
 * (P1-AUTH-04): new organizations start with {@link #DEFAULTS} and the owner edits them in Settings → Billing. */
public record InvoiceDetails(
		@Min(1) @Max(28) int dueDay,
		@NotBlank @Size(max = 10) @Pattern(regexp = "[A-Z0-9-]+", message = "Use capital letters, digits or -") String invoicePrefix,
		@NotBlank @Size(max = 10) @Pattern(regexp = "[A-Z0-9-]+", message = "Use capital letters, digits or -") String receiptPrefix,
		@Size(max = 100) @Pattern(regexp = "^$|[\\w.\\-]+@[\\w]+", message = "Enter a UPI ID like name@bank") String upiId) {

	/** Due on the 5th, INV/… and RCP/… numbers, no UPI ID yet. */
	public static final InvoiceDetails DEFAULTS = new InvoiceDetails(5, "INV", "RCP", null);
}
