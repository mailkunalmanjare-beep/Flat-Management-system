package com.flatapp.platform;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/** Table {@code org_settings} (migrations 0001, 0003): invoice details, billing and reminder rules (P1-BILL-02, P1-SET-01). */
@Entity
@Table(name = "org_settings")
public class OrgSettings {

	@Id
	@Column(name = "org_id")
	private UUID orgId;

	@Column(name = "due_day", nullable = false)
	private int dueDay;

	@Column(name = "lead_days", nullable = false)
	private int leadDays = 5;

	@Column(name = "grace_days", nullable = false)
	private int graceDays = 3;

	@Column(name = "late_fee_type", nullable = false)
	private String lateFeeType = "NONE";

	@Column(name = "late_fee_value", nullable = false, precision = 12, scale = 2)
	private BigDecimal lateFeeValue = BigDecimal.ZERO;

	@JdbcTypeCode(SqlTypes.ARRAY)
	@Column(name = "reminder_offsets", nullable = false)
	private Integer[] reminderOffsets = { -3, 0, 3, 7 };

	@Column(name = "reminders_enabled", nullable = false)
	private boolean remindersEnabled = true;

	@Column(name = "allow_partial_payments", nullable = false)
	private boolean allowPartialPayments = true;

	@Column(name = "invoice_prefix", nullable = false)
	private String invoicePrefix;

	@Column(name = "receipt_prefix", nullable = false)
	private String receiptPrefix;

	@Column(name = "upi_id")
	private String upiId;

	@JdbcTypeCode(SqlTypes.JSON)
	@Column(name = "bank_details")
	private Map<String, String> bankDetails;

	@Column(name = "logo_key")
	private String logoKey;

	@Column(name = "brand_name")
	private String brandName;

	protected OrgSettings() {
	}

	OrgSettings(UUID orgId, InvoiceDetails details) {
		this.orgId = orgId;
		this.dueDay = details.dueDay();
		this.invoicePrefix = details.invoicePrefix();
		this.receiptPrefix = details.receiptPrefix();
		this.upiId = details.upiId();
	}

	void apply(SettingsRequest r) {
		dueDay = r.dueDay();
		leadDays = r.leadDays();
		graceDays = r.graceDays();
		lateFeeType = r.lateFeeType();
		lateFeeValue = "NONE".equals(r.lateFeeType()) ? BigDecimal.ZERO : r.lateFeeValue();
		reminderOffsets = r.reminderOffsets().stream().distinct().sorted().toArray(Integer[]::new);
		remindersEnabled = r.remindersEnabled();
		allowPartialPayments = r.allowPartialPayments();
		invoicePrefix = r.invoicePrefix();
		receiptPrefix = r.receiptPrefix();
		upiId = r.upiId() == null || r.upiId().isBlank() ? null : r.upiId().trim();
		bankDetails = r.bankDetails() == null || r.bankDetails().isEmpty() ? null : r.bankDetails();
	}

	/** P1-SET-05: blank name = the organization's name; null logo = the FlatDesk mark. */
	void brand(String name, String logo) {
		brandName = name == null || name.isBlank() ? null : name.trim();
		logoKey = logo == null || logo.isBlank() ? null : logo;
	}

	String brandName() {
		return brandName;
	}

	public Settings view() {
		return new Settings(orgId, dueDay, leadDays, graceDays, lateFeeType, lateFeeValue, List.of(reminderOffsets),
				remindersEnabled, allowPartialPayments, invoicePrefix, receiptPrefix, upiId, bankDetails, logoKey);
	}

	/** Read-only view other modules use. */
	public record Settings(UUID orgId, int dueDay, int leadDays, int graceDays, String lateFeeType, BigDecimal lateFeeValue,
			List<Integer> reminderOffsets, boolean remindersEnabled, boolean allowPartialPayments, String invoicePrefix,
			String receiptPrefix, String upiId, Map<String, String> bankDetails, String logoKey) {
	}

}
