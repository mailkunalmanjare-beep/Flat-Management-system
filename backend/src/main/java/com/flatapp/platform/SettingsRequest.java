package com.flatapp.platform;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** P1-BILL-02 / P1-SET-01 billing + reminder rules; limits match the {@code org_settings} checks. The logo is set with the brand (P1-SET-05). */
public record SettingsRequest(
		@Min(1) @Max(28) int dueDay,
		@Min(0) @Max(20) int leadDays,
		@Min(0) @Max(30) int graceDays,
		@NotNull @Pattern(regexp = "NONE|FIXED|PERCENT") String lateFeeType,
		@NotNull @DecimalMin("0") @DecimalMax("100000") BigDecimal lateFeeValue,
		@NotNull @Size(max = 8) List<@NotNull @Min(-30) @Max(30) Integer> reminderOffsets,
		boolean remindersEnabled,
		boolean allowPartialPayments,
		@NotBlank @Size(max = 10) @Pattern(regexp = "[A-Z0-9-]+", message = "Use capital letters, digits or -") String invoicePrefix,
		@NotBlank @Size(max = 10) @Pattern(regexp = "[A-Z0-9-]+", message = "Use capital letters, digits or -") String receiptPrefix,
		@Size(max = 100) @Pattern(regexp = "^$|[\\w.\\-]+@[\\w]+", message = "Enter a UPI ID like name@bank") String upiId,
		@Size(max = 6) Map<@Pattern(regexp = "accountName|accountNumber|ifsc|bankName|branch") String, @Size(max = 100) String> bankDetails) {
}
