package com.flatapp.payment;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code payments} (migration 0003), P1-PAY. Never updated or deleted: a mistake gets a REVERSAL row. */
@Entity
@Table(name = "payments")
class Payment {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "invoice_id", updatable = false)
	UUID invoiceId;

	@Column(name = "occupant_id", updatable = false)
	UUID occupantId;

	@Column(name = "flat_id", updatable = false)
	UUID flatId;

	@Column(name = "deposit_id", updatable = false)
	UUID depositId;

	@Column(nullable = false, updatable = false)
	String type;

	@Column(nullable = false, updatable = false, precision = 12, scale = 2)
	BigDecimal amount;

	@Column(nullable = false, updatable = false)
	String mode;

	String reference;

	String note;

	@Column(name = "paid_at", nullable = false, updatable = false)
	Instant paidAt;

	@Column(name = "receipt_no", updatable = false)
	String receiptNo;

	@Column(nullable = false, updatable = false)
	String source = "MANUAL";

	@Column(name = "gateway_payment_id", updatable = false)
	String gatewayPaymentId;

	@Column(name = "reverses_payment_id", updatable = false)
	UUID reversesPaymentId;

	@Column(name = "idempotency_key", updatable = false)
	String idempotencyKey;

	@Column(name = "created_by", updatable = false)
	UUID createdBy;

	protected Payment() {
	}

	Payment(UUID orgId, String type, BigDecimal amount, String mode, UUID createdBy) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.type = type;
		this.amount = amount;
		this.mode = mode;
		this.createdBy = createdBy;
		this.paidAt = Instant.now();
	}

	PaymentService.PaymentInfo info() {
		return new PaymentService.PaymentInfo(id, type, amount, mode, receiptNo, invoiceId, flatId);
	}

}
