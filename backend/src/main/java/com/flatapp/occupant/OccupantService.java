package com.flatapp.occupant;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import jakarta.persistence.LockModeType;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;

/**
 * Occupants, leases, deposits, documents (P1-OCC-01..05, 07). Reads for screens go through the Data API;
 * this service holds the writes and the small public API billing/payment use.
 */
@Service
public class OccupantService {

	public record LeaseInfo(UUID id, UUID flatId, UUID occupantId, LocalDate startDate, LocalDate endDate, LocalDate endedOn,
			BigDecimal monthlyRent, BigDecimal depositAmount, String status, int dueDay, int graceDays) {
	}

	public record OccupantInfo(UUID id, UUID flatId, String name, String phone, String email, UUID userId, String status) {
	}

	public record Deduction(String label, BigDecimal amount) {
	}

	/** Published when a lease is saved; billing makes the first bill after commit (P1-BILL-03). */
	public record LeaseCreated(UUID orgId, UUID leaseId, UUID createdBy) {
	}

	/** ADR-039: published inside the move-out transaction; the resident module closes these occupants' invites. */
	public record MovedOut(UUID orgId, List<UUID> occupantIds) {
	}

	public record Onboarded(UUID occupantId, UUID leaseId) {
	}

	/** P1-OCC-01/02 one-step add: who + rent terms. Rent must be more than 0; deposit may be 0. */
	public record OnboardRequest(
			@NotNull UUID flatId,
			@NotBlank @Size(max = 100) String name,
			@NotBlank @Pattern(regexp = OccupantController.PHONE, message = "Enter a 10-digit Indian mobile number") String phone,
			@Email @Size(max = 120) String email,
			@NotNull LocalDate startDate,
			LocalDate endDate,
			@NotNull @DecimalMin(value = "0.01", message = "Enter the monthly rent") @DecimalMax("10000000") BigDecimal monthlyRent,
			@DecimalMin("0") @DecimalMax("100000000") BigDecimal depositAmount,
			@NotNull @Min(1) @Max(28) Integer dueDay,
			@NotNull @Min(0) @Max(15) Integer graceDays) {
	}

	public record DepositInfo(UUID id, UUID leaseId, BigDecimal amount, BigDecimal received, BigDecimal refunded,
			List<Deduction> deductions, String status) {

		public BigDecimal totalDeductions() {
			return deductions.stream().map(Deduction::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
		}
	}

	private final OccupantRepository occupants;
	private final LeaseRepository leases;
	private final DepositRepository deposits;
	private final DocumentRepository documents;
	private final PropertyService properties;
	private final OrganizationService organizations;
	private final ApplicationEventPublisher events;

	OccupantService(OccupantRepository occupants, LeaseRepository leases, DepositRepository deposits,
			DocumentRepository documents, PropertyService properties, OrganizationService organizations, ApplicationEventPublisher events) {
		this.organizations = organizations;
		this.events = events;
		this.occupants = occupants;
		this.leases = leases;
		this.deposits = deposits;
		this.documents = documents;
		this.properties = properties;
	}

	// --- occupants (P1-OCC-01) -------------------------------------------------------

	/**
	 * P1-OCC-01/02 "Add occupant" with rent terms: occupant + lease + deposit in one transaction. If any part fails
	 * (e.g. the flat already has a lease) nothing is saved. The tenant fills the rest of their details through KYC.
	 */
	@Transactional
	public Onboarded onboard(Tenant t, OnboardRequest r) {
		UUID occupantId = createOccupant(t, new OccupantController.OccupantRequest(r.flatId(), r.name(), r.phone(), r.email(), "TENANT",
				null, null, null, null, null, null, null, null, null, null, null, null, null));
		UUID leaseId = createLease(t, new OccupantController.LeaseRequest(r.flatId(), occupantId, r.startDate(), r.endDate(),
				r.monthlyRent(), r.depositAmount(), null, r.dueDay(), r.graceDays()));
		return new Onboarded(occupantId, leaseId);
	}

	@Transactional
	public UUID createOccupant(Tenant t, OccupantController.OccupantRequest req) {
		properties.flatInfo(t.orgId(), req.flatId());
		Occupant o = new Occupant(t.orgId(), req.flatId(), t.userId());
		o.apply(req);
		return occupants.save(o).id;
	}

	@Transactional
	public void updateOccupant(Tenant t, UUID id, OccupantController.OccupantRequest req) {
		Occupant o = occupant(t.orgId(), id);
		if (!o.flatId.equals(req.flatId())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "FLAT_CHANGE_NOT_ALLOWED", "An occupant cannot move to another flat", "flatId");
		}
		o.apply(req);
	}

	/** Only an occupant without any lease can be removed (a mistake); others move out. */
	@Transactional
	public void removeOccupant(Tenant t, UUID id) {
		Occupant o = occupant(t.orgId(), id);
		if (leases.existsByOccupantIdAndDeletedAtIsNull(id)) {
			throw new ApiException(HttpStatus.CONFLICT, "OCCUPANT_HAS_LEASE", "This occupant has a lease. Use Move out instead.");
		}
		o.deletedAt = Instant.now();
	}

	// --- leases (P1-OCC-02/03) and deposits (P1-OCC-05) --------------------------------

	@Transactional
	public UUID createLease(Tenant t, OccupantController.LeaseRequest req) {
		Occupant o = occupant(t.orgId(), req.occupantId());
		if (!o.flatId.equals(req.flatId()) || !"ACTIVE".equals(o.status)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "OCCUPANT_NOT_IN_FLAT", "Choose a current occupant of this flat", "occupantId");
		}
		if (leases.findActive(t.orgId(), req.flatId()).isPresent()) {
			throw new ApiException(HttpStatus.CONFLICT, "LEASE_ALREADY_ACTIVE", "This flat already has an active lease. End it first.");
		}
		Lease l = new Lease(t.orgId(), req.flatId(), req.occupantId(), t.userId());
		l.startDate = req.startDate();
		l.endDate = req.endDate();
		l.monthlyRent = Money.round(req.monthlyRent());
		l.depositAmount = Money.round(req.depositAmount() == null ? BigDecimal.ZERO : req.depositAmount());
		l.rentIncreasePct = req.rentIncreasePct() == null ? BigDecimal.ZERO : req.rentIncreasePct();
		var s = organizations.settings(t.orgId());
		l.dueDay = req.dueDay() == null ? s.dueDay() : req.dueDay();
		l.graceDays = req.graceDays() == null ? Math.min(s.graceDays(), 15) : req.graceDays();
		try {
			leases.saveAndFlush(l);
		}
		catch (DataIntegrityViolationException e) {
			// leases_one_active caught a parallel request
			throw new ApiException(HttpStatus.CONFLICT, "LEASE_ALREADY_ACTIVE", "This flat already has an active lease. End it first.");
		}
		deposits.save(new Deposit(t.orgId(), l.id, l.depositAmount));
		properties.setOccupied(t.orgId(), req.flatId(), true);
		events.publishEvent(new LeaseCreated(t.orgId(), l.id, t.userId()));
		return l.id;
	}

	/** End date, rent (for future invoices) and yearly increase of an active lease. */
	@Transactional
	public void updateLease(Tenant t, UUID id, OccupantController.LeaseUpdate req) {
		Lease l = leases.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Lease"));
		if (!"ACTIVE".equals(l.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "LEASE_NOT_ACTIVE", "Only an active lease can be changed");
		}
		if (req.endDate() != null && req.endDate().isBefore(l.startDate)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "End date must be after the start date", "endDate");
		}
		l.endDate = req.endDate();
		l.monthlyRent = Money.round(req.monthlyRent());
		l.rentIncreasePct = req.rentIncreasePct() == null ? BigDecimal.ZERO : req.rentIncreasePct();
		if (req.dueDay() != null) {
			l.dueDay = req.dueDay();
		}
		if (req.graceDays() != null) {
			l.graceDays = req.graceDays();
		}
	}

	@Transactional
	public void setDeductions(Tenant t, UUID depositId, List<Deduction> list) {
		Deposit d = deposits.lock(depositId, t.orgId()).orElseThrow(() -> ApiException.notFound("Deposit"));
		if ("SETTLED".equals(d.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "DEPOSIT_SETTLED", "This deposit is already settled");
		}
		d.deductions = list.stream().map(x -> new Deduction(x.label().trim(), Money.round(x.amount()))).toList();
	}

	// --- documents (P1-OCC-04) --------------------------------------------------------------

	@Transactional
	public UUID addDocument(Tenant t, UUID occupantId, String docType, String fileKey, String fileName, String status) {
		return addDocument(t, occupantId, docType, fileKey, fileName, status, null);
	}

	/** KYC documents are one per type: a new Aadhaar / PAN / photo / signature replaces the previous one. */
	static final java.util.Set<String> ONE_PER_TYPE = java.util.Set.of("AADHAAR", "PAN", "PHOTO", "SIGNATURE", "PASSPORT");

	@Transactional
	public UUID addDocument(Tenant t, UUID occupantId, String docType, String fileKey, String fileName, String status, String idLast4) {
		occupant(t.orgId(), occupantId);
		// Keys are issued by the file module as "{kind}/{org}/…": a key from another org is refused.
		if (!fileKey.startsWith("documents/" + t.orgId() + "/")) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILE_KEY", "Upload the file again", "fileKey");
		}
		if (ONE_PER_TYPE.contains(docType)) {
			documents.findByOccupantIdAndOrgIdAndDocTypeAndDeletedAtIsNull(occupantId, t.orgId(), docType).forEach(d -> d.deletedAt = Instant.now());
		}
		OccupantDocument d = new OccupantDocument(t.orgId(), occupantId, docType, fileKey, fileName, t.userId(), status);
		d.idLast4 = idLast4 == null || idLast4.isBlank() ? null : idLast4.trim().toUpperCase();
		UUID id = documents.save(d).id;
		if (KYC_TYPES.contains(docType)) {
			kycRecheck(t.orgId(), occupantId);
		}
		return id;
	}

	@Transactional
	public void removeDocument(Tenant t, UUID id) {
		OccupantDocument d = documents.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Document"));
		d.deletedAt = Instant.now();
		if (KYC_TYPES.contains(d.docType)) {
			kycRecheck(t.orgId(), d.occupantId);
		}
	}

	// --- public API for billing / payment / resident ---------------------------------------

	@Transactional(readOnly = true)
	public LeaseInfo lease(UUID orgId, UUID leaseId) {
		return leases.findLive(leaseId, orgId).orElseThrow(() -> ApiException.notFound("Lease")).info();
	}

	@Transactional(readOnly = true)
	public Optional<LeaseInfo> activeLease(UUID orgId, UUID flatId) {
		return leases.findActive(orgId, flatId).map(Lease::info);
	}

	/** Active leases of an org that overlap [from, to] (monthly invoice generation). */
	@Transactional(readOnly = true)
	public List<LeaseInfo> activeLeases(UUID orgId, LocalDate from, LocalDate to) {
		return leases.activeOverlapping(orgId, from, to).stream().map(Lease::info).toList();
	}

	@Transactional(readOnly = true)
	public OccupantInfo occupantInfo(UUID orgId, UUID occupantId) {
		Occupant o = occupant(orgId, occupantId);
		return new OccupantInfo(o.id, o.flatId, o.name, o.phone, o.email, o.userId, o.status);
	}

	/** Current occupants of a flat (reminders, notices, invites). */
	@Transactional(readOnly = true)
	public List<OccupantInfo> currentOccupants(UUID orgId, UUID flatId) {
		return occupants.current(orgId, flatId).stream()
			.map(o -> new OccupantInfo(o.id, o.flatId, o.name, o.phone, o.email, o.userId, o.status))
			.toList();
	}

	public record ResidentProfile(String name, String phone, String email, String permanentAddress, String occupation,
			Integer membersCount, String emergencyName, String emergencyPhone, java.time.LocalDate dateOfBirth, String gender,
			String policeStation, String policeVerificationRef) {
	}

	/** KYC: the tenant submits their own details from the resident app (the caller checked it is their occupancy). */
	@Transactional
	public void updateResidentProfile(UUID orgId, UUID occupantId, ResidentProfile p) {
		occupant(orgId, occupantId).applyResidentProfile(p);
		kycRecheck(orgId, occupantId);
	}

	/** The four documents that make a KYC complete (with the saved profile). */
	static final java.util.Set<String> KYC_TYPES = java.util.Set.of("AADHAAR", "PAN", "PHOTO", "SIGNATURE");

	/** ADR-036: after any change to the profile or a KYC document, move the KYC status on. */
	private void kycRecheck(UUID orgId, UUID occupantId) {
		Occupant o = occupant(orgId, occupantId);
		o.kycChanged(o.profileSubmittedAt != null && documents.countKyc(occupantId, orgId, KYC_TYPES) == KYC_TYPES.size());
	}

	/** ADR-036: the owner approves (all four documents become approved) or rejects with a reason. */
	@Transactional
	public UUID reviewKyc(Tenant t, UUID occupantId, boolean approve, String reason) {
		Occupant o = occupant(t.orgId(), occupantId);
		o.reviewKyc(approve, reason, t.userId());
		if (approve) {
			for (String type : KYC_TYPES) {
				documents.findByOccupantIdAndOrgIdAndDocTypeAndDeletedAtIsNull(occupantId, t.orgId(), type).forEach(d -> d.status = "APPROVED");
			}
		}
		return o.userId;
	}

	/** P2-RES-02: link a signed-in resident to the occupant they were invited as. */
	@Transactional
	public void linkUser(UUID orgId, UUID occupantId, UUID userId) {
		occupant(orgId, occupantId).userId = userId;
	}

	/** Move-out step 1 (P1-OCC-06): lease ENDED, occupants MOVED_OUT, flat VACANT. */
	@Transactional
	public LeaseInfo endLease(UUID orgId, UUID leaseId, LocalDate endedOn) {
		Lease l = leases.findLive(leaseId, orgId).orElseThrow(() -> ApiException.notFound("Lease"));
		if (!"ACTIVE".equals(l.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "LEASE_NOT_ACTIVE", "This lease has already ended");
		}
		if (endedOn.isBefore(l.startDate)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Move-out date is before the lease start", "endDate");
		}
		l.status = "ENDED";
		l.endedOn = endedOn;
		List<UUID> gone = new java.util.ArrayList<>();
		for (Occupant o : occupants.current(orgId, l.flatId)) {
			o.status = "MOVED_OUT";
			o.movedOutOn = endedOn;
			gone.add(o.id);
		}
		properties.setOccupied(orgId, l.flatId, false);
		events.publishEvent(new MovedOut(orgId, gone));
		return l.info();
	}

	@Transactional(readOnly = true)
	public DepositInfo depositOfLease(UUID orgId, UUID leaseId) {
		return deposits.findByLeaseIdAndOrgId(leaseId, orgId).orElseThrow(() -> ApiException.notFound("Deposit")).info();
	}

	/** Deposit money in (P1-PAY-07); joins the payment transaction, deposit row locked. */
	@Transactional
	public DepositInfo depositReceived(UUID orgId, UUID depositId, BigDecimal amount) {
		Deposit d = deposits.lock(depositId, orgId).orElseThrow(() -> ApiException.notFound("Deposit"));
		if ("SETTLED".equals(d.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "DEPOSIT_SETTLED", "This deposit is already settled");
		}
		if (d.received.add(amount).compareTo(d.amount) > 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_EXCEEDS_DEPOSIT",
					"Only " + Money.inr(d.amount.subtract(d.received)) + " of the deposit is still to be received", "amount");
		}
		d.received = d.received.add(amount);
		d.status = "HELD";
		return d.info();
	}

	/** Deposit money back (refund), never more than was received. */
	@Transactional
	public DepositInfo depositRefunded(UUID orgId, UUID depositId, BigDecimal amount) {
		Deposit d = deposits.lock(depositId, orgId).orElseThrow(() -> ApiException.notFound("Deposit"));
		if (d.refunded.add(amount).compareTo(d.received) > 0) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "AMOUNT_EXCEEDS_DEPOSIT", "Refund is more than the deposit held", "amount");
		}
		d.refunded = d.refunded.add(amount);
		return d.info();
	}

	/** Reverses a deposit-received payment (P1-PAY-08). */
	@Transactional
	public void depositReceivedReversed(UUID orgId, UUID depositId, BigDecimal amount) {
		Deposit d = deposits.lock(depositId, orgId).orElseThrow(() -> ApiException.notFound("Deposit"));
		if (d.received.subtract(amount).compareTo(d.refunded) < 0 || "SETTLED".equals(d.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "DEPOSIT_ALREADY_USED", "This deposit was already refunded or settled");
		}
		d.received = d.received.subtract(amount);
		d.status = d.received.signum() == 0 ? "PENDING" : "HELD";
	}

	@Transactional
	public DepositInfo settleDeposit(UUID orgId, UUID depositId) {
		Deposit d = deposits.lock(depositId, orgId).orElseThrow(() -> ApiException.notFound("Deposit"));
		d.status = "SETTLED";
		return d.info();
	}

	private Occupant occupant(UUID orgId, UUID id) {
		return occupants.findLive(id, orgId).orElseThrow(() -> ApiException.notFound("Occupant"));
	}

}

interface OccupantRepository extends JpaRepository<Occupant, UUID> {

	@Query("select o from Occupant o where o.id = :id and o.orgId = :orgId and o.deletedAt is null")
	Optional<Occupant> findLive(UUID id, UUID orgId);

	@Query("select o from Occupant o where o.orgId = :orgId and o.flatId = :flatId and o.status = 'ACTIVE' and o.deletedAt is null order by o.kind desc")
	List<Occupant> current(UUID orgId, UUID flatId);

}

interface LeaseRepository extends JpaRepository<Lease, UUID> {

	@Query("select l from Lease l where l.id = :id and l.orgId = :orgId and l.deletedAt is null")
	Optional<Lease> findLive(UUID id, UUID orgId);

	@Query("select l from Lease l where l.orgId = :orgId and l.flatId = :flatId and l.status = 'ACTIVE' and l.deletedAt is null")
	Optional<Lease> findActive(UUID orgId, UUID flatId);

	@Query("""
			select l from Lease l where l.orgId = :orgId and l.status = 'ACTIVE' and l.deletedAt is null
			  and l.startDate <= :to and (l.endDate is null or l.endDate >= :from)""")
	List<Lease> activeOverlapping(UUID orgId, LocalDate from, LocalDate to);

	boolean existsByOccupantIdAndDeletedAtIsNull(UUID occupantId);

}

interface DepositRepository extends JpaRepository<Deposit, UUID> {

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select d from Deposit d where d.id = :id and d.orgId = :orgId")
	Optional<Deposit> lock(UUID id, UUID orgId);

	Optional<Deposit> findByLeaseIdAndOrgId(UUID leaseId, UUID orgId);

}

interface DocumentRepository extends JpaRepository<OccupantDocument, UUID> {

	@Query("select d from OccupantDocument d where d.id = :id and d.orgId = :orgId and d.deletedAt is null")
	Optional<OccupantDocument> findLive(UUID id, UUID orgId);

	List<OccupantDocument> findByOccupantIdAndOrgIdAndDocTypeAndDeletedAtIsNull(UUID occupantId, UUID orgId, String docType);

	@Query("""
			select count(distinct d.docType) from OccupantDocument d where d.occupantId = :occupantId and d.orgId = :orgId
			and d.deletedAt is null and d.status <> 'REJECTED' and d.docType in :types""")
	long countKyc(UUID occupantId, UUID orgId, java.util.Collection<String> types);

}
