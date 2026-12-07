package com.flatapp.platform;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.file.FileService;

/** Public API of the platform module: organizations, settings, plans and plan gating (PRD §9). */
@Service
public class OrganizationService {

	/** Features a plan can unlock (plan_features.feature, migration 0001b). */
	public static final Set<String> FEATURES = Set.of("AUTO_INVOICE", "RAZORPAY_LINKS", "REMINDERS", "REPORTS",
			"RESIDENT_APP", "GUARD_APP", "SUB_ADMINS", "STAFF", "VENDORS", "PARKING", "METER_BILLING", "AUTOPAY", "ESIGN",
			"CHECKLISTS", "AMENITIES");

	public record PlanView(String code, String name, BigDecimal pricePerFlat, Integer maxFlats, int monthlyMessages,
			List<String> features) {
	}

	public record PlanRequest(String name, BigDecimal pricePerFlat, Integer maxFlats, int monthlyMessages, List<String> features) {
	}

	private final OrganizationRepository organizations;
	private final OrgSettingsRepository settings;
	private final PlanRepository plans;
	private final FileService files;

	OrganizationService(OrganizationRepository organizations, OrgSettingsRepository settings, PlanRepository plans, FileService files) {
		this.organizations = organizations;
		this.settings = settings;
		this.plans = plans;
		this.files = files;
	}

	/** New organization on a 14-day Pro trial, with its settings. Joins the caller's transaction. */
	@Transactional
	public Organization create(String name, InvoiceDetails details) {
		Organization org = organizations.save(new Organization(name.trim()));
		settings.save(new OrgSettings(org.getId(), details));
		return org;
	}

	@Transactional(readOnly = true)
	public Optional<Organization> find(UUID id) {
		return organizations.findById(id);
	}

	/** Flat limit of the organization's plan; empty = unlimited (PRD §9). */
	@Transactional(readOnly = true)
	public Optional<Integer> maxFlats(UUID orgId) {
		return Optional.ofNullable(organizations.maxFlats(orgId));
	}

	@Transactional(readOnly = true)
	public int monthlyMessages(UUID orgId) {
		Integer n = organizations.monthlyMessages(orgId);
		return n == null ? 0 : n;
	}

	/** Plan gating ({@code @RequiresFeature} in the PRD): true if the org's plan unlocks the feature. */
	@Transactional(readOnly = true)
	public boolean hasFeature(UUID orgId, String feature) {
		return organizations.hasFeature(orgId, feature);
	}

	/** Throws 403 PLAN_FEATURE with an upgrade message when the plan lacks the feature. */
	public void requireFeature(UUID orgId, String feature, String what) {
		if (!hasFeature(orgId, feature)) {
			throw new ApiException(HttpStatus.FORBIDDEN, "PLAN_FEATURE", what + " is not in your plan. Upgrade your plan to use it.");
		}
	}

	/** Active organizations whose plan has the feature (background jobs). */
	@Transactional(readOnly = true)
	public List<UUID> activeOrgsWithFeature(String feature) {
		return organizations.activeWithFeature(feature);
	}

	/** Active orgs, remembered for 60 s: this check runs on every API call and the database is ~300 ms away. */
	private final java.util.Map<UUID, java.time.Instant> activeUntil = new java.util.concurrent.ConcurrentHashMap<>();

	@Transactional(readOnly = true)
	public boolean isActive(UUID orgId) {
		var until = activeUntil.get(orgId);
		if (until != null && until.isAfter(java.time.Instant.now())) {
			return true;
		}
		boolean active = organizations.findById(orgId).map(o -> "ACTIVE".equals(o.getStatus())).orElse(false);
		if (active) {
			activeUntil.put(orgId, java.time.Instant.now().plusSeconds(60));
		}
		else {
			activeUntil.remove(orgId);
		}
		return active;
	}

	// --- settings (P1-BILL-02, P1-SET-01) ----------------------------------------------------

	@Transactional(readOnly = true)
	public OrgSettings.Settings settings(UUID orgId) {
		return settings.findById(orgId).orElseThrow(() -> ApiException.notFound("Settings")).view();
	}

	@Transactional
	public OrgSettings.Settings updateSettings(UUID orgId, SettingsRequest req) {
		if ("PERCENT".equals(req.lateFeeType()) && req.lateFeeValue().compareTo(BigDecimal.valueOf(100)) > 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "A percentage late fee must be 100 or less", "lateFeeValue");
		}
		OrgSettings s = settings.findById(orgId).orElseThrow(() -> ApiException.notFound("Settings"));
		s.apply(req);
		return s.view();
	}

	/**
	 * P1-BILL-06 / P1-PAY-03: next "INV/2026-27/0001" or "RCP/2026-27/0001" for the org.
	 * Must run inside the caller's transaction: the sequence row stays locked until it commits,
	 * and a rollback gives the number back, so failures leave no gaps.
	 */
	@Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
	public String nextNumber(UUID orgId, String type, LocalDate date) {
		var s = settings(orgId);
		String fy = Money.financialYear(date);
		int n = organizations.nextNumber(orgId, type, fy);
		return Money.documentNumber("INVOICE".equals(type) ? s.invoicePrefix() : s.receiptPrefix(), fy, n);
	}

	/** P1-SET-01 name + P1-SET-05 brand (owner only, checked by the caller). */
	@Transactional
	public void updateOrganization(UUID orgId, String name, String brandName, String logoKey) {
		if (logoKey != null && !logoKey.isBlank() && !(logoKey.startsWith("logos/") && FileService.belongsTo(orgId, logoKey))) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILE_KEY", "Upload the logo again", "logoKey");
		}
		organizations.findById(orgId).orElseThrow(() -> ApiException.notFound("Organization")).rename(name.trim());
		settings.findById(orgId).orElseThrow(() -> ApiException.notFound("Settings")).brand(brandName, logoKey);
	}

	/** P1-SET-05: what tenants and staff see instead of "FlatDesk". */
	public record Brand(String name, String logoKey) {
	}

	@Transactional(readOnly = true)
	public Brand brand(UUID orgId) {
		Organization org = organizations.findById(orgId).orElseThrow(() -> ApiException.notFound("Organization"));
		var s = settings.findById(orgId);
		String name = s.map(OrgSettings::brandName).orElse(null);
		return new Brand(name == null ? org.getName() : name, s.map(x -> x.view().logoKey()).orElse(null));
	}

	/** 15-minute link to the logo; null when there is none or storage is down (the apps show the FlatDesk mark). */
	public String logoUrl(Brand b, UUID orgId) {
		if (b.logoKey() == null) {
			return null;
		}
		try {
			return files.downloadUrl(orgId, b.logoKey());
		}
		catch (ApiException e) {
			return null;
		}
	}

	/** Logo bytes for PDF headers; null when there is none or it can't be read (the PDF prints the name only). */
	public byte[] logo(Brand b, UUID orgId) {
		if (b.logoKey() == null) {
			return null;
		}
		try {
			return files.read(orgId, b.logoKey());
		}
		catch (ApiException e) {
			return null;
		}
	}

	// --- plans and organizations for the operator (P1-OPS-01..03) and subscription (P1-SET-02/03) ---

	@Transactional(readOnly = true)
	public List<PlanView> plans() {
		return plans.findAll().stream().sorted((a, b) -> a.pricePerFlat.compareTo(b.pricePerFlat))
			.map(p -> new PlanView(p.code, p.name, p.pricePerFlat, p.maxFlats, p.monthlyMessages, organizations.features(p.code)))
			.toList();
	}

	@Transactional
	public void updatePlan(String code, PlanRequest req) {
		Plan p = plans.findById(code).orElseThrow(() -> ApiException.notFound("Plan"));
		if (req.features().stream().anyMatch(f -> !FEATURES.contains(f))) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Unknown feature", "features");
		}
		p.name = req.name().trim();
		p.pricePerFlat = Money.round(req.pricePerFlat());
		p.maxFlats = req.maxFlats();
		p.monthlyMessages = req.monthlyMessages();
		organizations.clearFeatures(code);
		for (String f : req.features()) {
			organizations.addFeature(code, f);
		}
	}

	/** Operator sets an org's plan (after a paid subscription, or by hand). */
	@Transactional
	public void setPlan(UUID orgId, String planCode, LocalDate validTill) {
		if (!plans.existsById(planCode)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Unknown plan", "planCode");
		}
		organizations.findById(orgId).orElseThrow(() -> ApiException.notFound("Organization"))
			.setPlan(planCode, "FREE".equals(planCode) ? null : validTill);
	}

	/** P1-OPS-02: suspend / reactivate. A suspended org's users get 403 ORG_SUSPENDED on every API call. */
	@Transactional
	public void setStatus(UUID orgId, String status) {
		organizations.findById(orgId).orElseThrow(() -> ApiException.notFound("Organization")).setStatus(status);
		activeUntil.remove(orgId); // ponytail: per-instance cache; with several API instances a suspension lands within 60 s
	}

}

interface OrganizationRepository extends JpaRepository<Organization, UUID> {

	@Query(value = "select p.max_flats from organizations o join plans p on p.code = o.plan_code where o.id = :orgId",
			nativeQuery = true)
	Integer maxFlats(UUID orgId);

	@Query(value = "select p.monthly_messages from organizations o join plans p on p.code = o.plan_code where o.id = :orgId",
			nativeQuery = true)
	Integer monthlyMessages(UUID orgId);

	@Query(value = """
			select exists (select 1 from organizations o join plan_features f on f.plan_code = o.plan_code
			               where o.id = :orgId and f.feature = :feature)""", nativeQuery = true)
	boolean hasFeature(UUID orgId, String feature);

	@Query(value = """
			select o.id from organizations o join plan_features f on f.plan_code = o.plan_code
			where o.status = 'ACTIVE' and f.feature = :feature""", nativeQuery = true)
	List<UUID> activeWithFeature(String feature);

	@Query(value = "select public.next_number(:orgId, :type, :fy)", nativeQuery = true)
	int nextNumber(UUID orgId, String type, String fy);

	@Query(value = "select feature from plan_features where plan_code = :code order by feature", nativeQuery = true)
	List<String> features(String code);

	@Modifying
	@Query(value = "delete from plan_features where plan_code = :code", nativeQuery = true)
	void clearFeatures(String code);

	@Modifying
	@Query(value = "insert into plan_features (plan_code, feature) values (:code, :feature)", nativeQuery = true)
	void addFeature(String code, String feature);

}

interface OrgSettingsRepository extends JpaRepository<OrgSettings, UUID> {
}

interface PlanRepository extends JpaRepository<Plan, String> {
}
