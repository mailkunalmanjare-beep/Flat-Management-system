package com.flatapp.platform;

import java.time.LocalDate;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import com.flatapp.common.Money;

/** Table {@code organizations} (migration 0001). Timestamps are set by the database. */
@Entity
@Table(name = "organizations")
public class Organization {

	/** PRD §9: new organizations get a 14-day Pro trial, then fall back to Free (Cron "plan-expiry"). */
	static final int TRIAL_DAYS = 14;

	@Id
	private UUID id;

	@Column(nullable = false)
	private String name;

	@Column(name = "plan_code", nullable = false)
	private String planCode;

	@Column(name = "plan_valid_till")
	private LocalDate planValidTill;

	@Column(nullable = false)
	private String status;

	protected Organization() {
	}

	Organization(String name) {
		this.id = UUID.randomUUID();
		this.name = name;
		this.planCode = "PRO";
		this.planValidTill = Money.today().plusDays(TRIAL_DAYS);
		this.status = "ACTIVE";
	}

	void rename(String name) {
		this.name = name;
	}

	void setPlan(String planCode, LocalDate validTill) {
		this.planCode = planCode;
		this.planValidTill = validTill;
	}

	void setStatus(String status) {
		this.status = status;
	}

	public UUID getId() {
		return id;
	}

	public String getName() {
		return name;
	}

	public String getPlanCode() {
		return planCode;
	}

	public LocalDate getPlanValidTill() {
		return planValidTill;
	}

	public String getStatus() {
		return status;
	}

}
