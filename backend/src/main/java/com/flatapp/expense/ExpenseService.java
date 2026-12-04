package com.flatapp.expense;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.property.PropertyService;

/** P1-EXP-01..03: add/edit/remove expenses with an optional bill (storage key). List, filters and totals read the Data API. */
@Service
public class ExpenseService {

	record ExpenseRequest(
			@NotNull UUID propertyId,
			@NotNull @Pattern(regexp = "REPAIR|ELECTRICITY|WATER|SALARY|TAX|CLEANING|SECURITY|OTHER") String category,
			@NotNull @DecimalMin("0.01") @DecimalMax("100000000") BigDecimal amount,
			@NotNull LocalDate expenseDate,
			@Size(max = 120) String vendorName,
			@Size(max = 500) String note,
			@Size(max = 300) String billKey) {
	}

	private final ExpenseRepository expenses;
	private final PropertyService properties;

	ExpenseService(ExpenseRepository expenses, PropertyService properties) {
		this.expenses = expenses;
		this.properties = properties;
	}

	@Transactional
	public UUID save(Tenant t, UUID id, ExpenseRequest r) {
		properties.requireProperty(t.orgId(), r.propertyId());
		if (r.expenseDate().isAfter(Money.today())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Expense date cannot be in the future", "expenseDate");
		}
		if (r.billKey() != null && !r.billKey().isBlank() && !r.billKey().startsWith("expenses/" + t.orgId() + "/")) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILE_KEY", "Upload the bill again", "billKey");
		}
		Expense e = id == null ? new Expense(t.orgId(), t.userId()) : find(t, id);
		e.propertyId = r.propertyId();
		e.category = r.category();
		e.amount = Money.round(r.amount());
		e.expenseDate = r.expenseDate();
		e.vendorName = blank(r.vendorName());
		e.note = blank(r.note());
		e.billKey = blank(r.billKey());
		return expenses.save(e).id;
	}

	@Transactional
	public void remove(Tenant t, UUID id) {
		find(t, id).deletedAt = Instant.now();
	}

	private Expense find(Tenant t, UUID id) {
		return expenses.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Expense"));
	}

	private static String blank(String s) {
		return s == null || s.isBlank() ? null : s.trim();
	}

	@Entity
	@Table(name = "expenses")
	static class Expense {

		@Id
		UUID id;

		@Column(name = "org_id", nullable = false, updatable = false)
		UUID orgId;

		@Column(name = "property_id", nullable = false)
		UUID propertyId;

		@Column(nullable = false)
		String category;

		@Column(nullable = false, precision = 12, scale = 2)
		BigDecimal amount;

		@Column(name = "expense_date", nullable = false)
		LocalDate expenseDate;

		@Column(name = "vendor_name")
		String vendorName;

		String note;

		@Column(name = "bill_key")
		String billKey;

		@Column(name = "created_by", updatable = false)
		UUID createdBy;

		@Column(name = "deleted_at")
		Instant deletedAt;

		protected Expense() {
		}

		Expense(UUID orgId, UUID createdBy) {
			this.id = UUID.randomUUID();
			this.orgId = orgId;
			this.createdBy = createdBy;
		}

	}

	@RestController
	@RequestMapping("/api/v1/expenses")
	static class ExpenseController {

		record Created(UUID id) {
		}

		private final ExpenseService service;

		ExpenseController(ExpenseService service) {
			this.service = service;
		}

		@PostMapping
		@ResponseStatus(HttpStatus.CREATED)
		Created create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ExpenseRequest req) {
			return new Created(service.save(Tenant.admin(jwt), null, req));
		}

		@PutMapping("/{id}")
		@ResponseStatus(HttpStatus.NO_CONTENT)
		void update(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ExpenseRequest req) {
			service.save(Tenant.admin(jwt), id, req);
		}

		@DeleteMapping("/{id}")
		@ResponseStatus(HttpStatus.NO_CONTENT)
		void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
			service.remove(Tenant.admin(jwt), id);
		}

	}

}

interface ExpenseRepository extends JpaRepository<ExpenseService.Expense, UUID> {

	@Query("select e from Expense e where e.id = :id and e.orgId = :orgId and e.deletedAt is null")
	Optional<ExpenseService.Expense> findLive(UUID id, UUID orgId);

}
