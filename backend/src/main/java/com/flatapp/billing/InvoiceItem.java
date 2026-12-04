package com.flatapp.billing;

import java.math.BigDecimal;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code invoice_items} (migration 0003). */
@Entity
@Table(name = "invoice_items")
class InvoiceItem {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(name = "invoice_id", nullable = false, updatable = false)
	UUID invoiceId;

	@Column(name = "charge_type", nullable = false)
	String chargeType;

	@Column(nullable = false)
	String description;

	@Column(nullable = false, precision = 12, scale = 3)
	BigDecimal qty;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal rate;

	@Column(nullable = false, precision = 12, scale = 2)
	BigDecimal amount;

	protected InvoiceItem() {
	}

	InvoiceItem(UUID orgId, UUID invoiceId, InvoiceCalculator.Line line) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.invoiceId = invoiceId;
		this.chargeType = line.chargeType();
		this.description = line.description();
		this.qty = line.qty();
		this.rate = line.rate();
		this.amount = line.amount();
	}

}
