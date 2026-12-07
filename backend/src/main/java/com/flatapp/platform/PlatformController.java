package com.flatapp.platform;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/**
 * Settings writes (P1-BILL-02, P1-SET-01) and operator pages (P1-OPS-01..03).
 * The owner's settings, plan and usage screens read org_settings / organizations / plans from the Data API.
 */
@RestController
@RequestMapping("/api/v1")
class PlatformController {

	/** P1-SET-01 name; P1-SET-05 brand name (blank = the name) and logo key from {@code POST /files/upload-url} kind "logos". */
	record OrgNameRequest(@NotBlank @Size(max = 120) String name, @Size(max = 60) String brandName, @Size(max = 300) String logoKey) {
	}

	record OrgPlanRequest(@NotNull @Pattern(regexp = "FREE|BASIC|PRO|PREMIUM") String planCode, LocalDate validTill) {
	}

	record OrgStatusRequest(@NotNull @Pattern(regexp = "ACTIVE|SUSPENDED") String status) {
	}

	record PlanEdit(@NotBlank @Size(max = 40) String name, @NotNull @DecimalMin("0") @DecimalMax("10000") BigDecimal pricePerFlat,
			@Min(1) Integer maxFlats, @Min(0) int monthlyMessages, @NotNull List<String> features) {
	}

	/** P1-OPS-01 row. */
	record OrgRow(UUID id, String name, String planCode, LocalDate planValidTill, String status, long flats, Instant lastActivity) {
	}

	private final OrganizationService service;
	private final OpsRepository ops;

	PlatformController(OrganizationService service, OpsRepository ops) {
		this.service = service;
		this.ops = ops;
	}

	@PutMapping("/settings")
	OrgSettings.Settings updateSettings(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SettingsRequest req) {
		return service.updateSettings(Tenant.owner(jwt).orgId(), req);
	}

	@PutMapping("/organization")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void rename(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody OrgNameRequest req) {
		service.updateOrganization(Tenant.owner(jwt).orgId(), req.name(), req.brandName(), req.logoKey());
	}

	// --- Super Admin --------------------------------------------------------------------------

	@GetMapping("/ops/organizations")
	List<OrgRow> organizations(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return ops.rows().stream()
			.map(r -> new OrgRow((UUID) r[0], (String) r[1], (String) r[2],
					r[3] == null ? null : ((java.sql.Date) r[3]).toLocalDate(), (String) r[4], ((Number) r[5]).longValue(),
					(Instant) r[6]))
			.toList();
	}

	@PutMapping("/ops/organizations/{id}/status")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void setStatus(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OrgStatusRequest req) {
		Tenant.superAdmin(jwt);
		service.setStatus(id, req.status());
	}

	@PutMapping("/ops/organizations/{id}/plan")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void setPlan(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OrgPlanRequest req) {
		Tenant.superAdmin(jwt);
		service.setPlan(id, req.planCode(), req.validTill());
	}

	@GetMapping("/ops/plans")
	List<OrganizationService.PlanView> plans(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return service.plans();
	}

	@PutMapping("/ops/plans/{code}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updatePlan(@AuthenticationPrincipal Jwt jwt, @PathVariable String code, @Valid @RequestBody PlanEdit req) {
		Tenant.superAdmin(jwt);
		service.updatePlan(code, new OrganizationService.PlanRequest(req.name(), req.pricePerFlat(), req.maxFlats(),
				req.monthlyMessages(), req.features()));
	}

}

interface OpsRepository extends JpaRepository<Organization, UUID> {

	/** Operator list: plan, live flats, last write anywhere in the org (audit log). */
	@Query(value = """
			select o.id, o.name, o.plan_code, o.plan_valid_till, o.status,
			       (select count(*) from flats f where f.org_id = o.id and f.deleted_at is null) as flats,
			       (select max(a.at) from audit_logs a where a.org_id = o.id) as last_activity
			  from organizations o order by o.created_at desc""", nativeQuery = true)
	List<Object[]> rows();

}
