package com.flatapp.billing;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

/** Table {@code invoices} (migration 0003), P1-BILL-03..10. Money changes go through {@link BillingService} only. */
@Entity
@Table(name = "invoices")
class Invoice {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "flat_id", nullable = false, updatable = false)
	UUID flatId;

	@Column(name = "occupant_id")
	UUID occupantId;

	/** Grace this bill was made with (from its lease); OVERDUE from due_date + grace_days + 1. */
	@Column(name = "grace_days", nullable = false)
	int graceDays = 3;

	@Column(name = "lease_id")
	UUID leaseId;

	@Column(name = "invoice_no", nullable = false, updatable = false)
	String invoiceNo;

	@Column(nullable = false, updatable = false)
	String kind;

	String period;

	@Column(name = "issue_date", nullable = false)
	LocalDate issueDate;

	@Column(name = "due_date", nullable = false)
	LocalDate dueDate;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal subtotal = BigDecimal.ZERO;

	@Column(name = "late_fee", nullable = false, precision = 12, scale = 2)
	BigDecimal lateFee = BigDecimal.ZERO;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal discount = BigDecimal.ZERO;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal total = BigDecimal.ZERO;

	@Column(name = "amount_paid", nullable = false, precision = 12, scale = 2)
	BigDecimal amountPaid = BigDecimal.ZERO;

	@Column(nullable = false)
	String status = "UNPAID";

	@Column(name = "cancel_reason")
	String cancelReason;

	@Column(name = "cancelled_at")
	Instant cancelledAt;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	@Version
	int version;

	protected Invoice() {
	}

	Invoice(UUID orgId, UUID flatId, String kind, String invoiceNo, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.flatId = flatId;
		this.kind = kind;
		this.invoiceNo = invoiceNo;
		this.createdBy = createdBy;
	}

	BigDecimal balance() {
		return total.subtract(amountPaid);
	}

	/** Status after a payment or reversal; OVERDUE stays until fully paid (P1-BILL-07). */
	/** Computed, never typed: PAID (balance 0) · OVERDUE (after due date + grace, balance left) · PARTIAL · UNPAID. */
	void refreshStatus(LocalDate today) {
		if (amountPaid.compareTo(total) >= 0) {
			status = "PAID";
		}
		else if (!today.isBefore(dueDate.plusDays(graceDays + 1L))) {
			status = "OVERDUE";
		}
		else {
			status = amountPaid.signum() > 0 ? "PARTIAL" : "UNPAID";
		}
	}

	BillingService.InvoiceInfo info() {
		return new BillingService.InvoiceInfo(id, flatId, occupantId, leaseId, invoiceNo, kind, period, issueDate, dueDate, total,
				amountPaid, status);
	}

}
