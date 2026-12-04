package com.flatapp.platform;

import java.math.BigDecimal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code plans} (migrations 0001, 0001b): price, flat limit, message quota (PRD §9, P1-OPS-03). */
@Entity
@Table(name = "plans")
class Plan {

	@Id
	String code;

	@Column(nullable = false)
	String name;

	@Column(name = "price_per_flat", nullable = false, precision = 12, scale = 2)
	BigDecimal pricePerFlat;

	@Column(name = "max_flats")
	Integer maxFlats;

	@Column(name = "monthly_messages", nullable = false)
	int monthlyMessages;

	protected Plan() {
	}

}
