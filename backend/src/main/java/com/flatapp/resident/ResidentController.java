package com.flatapp.resident;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;
import com.flatapp.occupant.OccupantService;
import com.flatapp.payment.OnlinePaymentService;
import com.flatapp.payment.PaymentService;

/** Resident app writes (Phase 2). Everything the app only reads comes from the Data API under RLS. */
@RestController
@RequestMapping("/api/v1")
class ResidentController {

	static final String PHONE = "^\\+91[6-9]\\d{9}$";

	record FamilyRequest(@NotNull UUID flatId, @NotBlank @Size(max = 100) String name, @Size(max = 40) String relation,
			@NotNull @Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String phone) {
	}

	/** ADR-033 sign-in. */
	record LoginRequest(@NotBlank @Size(max = 100) String name,
			@NotNull @Pattern(regexp = PHONE, message = "Enter a 10-digit Indian mobile number") String phone,
			@NotNull @Pattern(regexp = "[0-9]{4}", message = "Enter the 4-digit PIN from your owner") String pin) {
	}

	record ComplaintRequest(@NotNull UUID flatId,
			@NotNull @Pattern(regexp = "PLUMBING|ELECTRICAL|CARPENTRY|CLEANING|SECURITY|LIFT|PAINTING|APPLIANCE|OTHER") String category,
			@NotBlank @Size(max = 120) String title, @Size(max = 2000) String description, @Size(max = 120) String preferredVisit,
			@Size(max = 5) List<String> photoKeys) {
	}

	record CommentRequest(@NotBlank @Size(max = 2000) String body, @Size(max = 5) List<String> fileKeys) {
	}

	record RateRequest(boolean fixed, @Min(1) @Max(5) Integer rating, @Size(max = 1000) String feedback) {
	}

	record CheckoutRequest(BigDecimal amount) {
	}

	record VerifyRequest(@NotBlank String orderId, @NotBlank String paymentId, @NotBlank String signature) {
	}

	record LeaseChangeRequest(@NotNull UUID flatId, @NotNull @Pattern(regexp = "RENEW|VACATE") String type,
			@NotNull LocalDate requestedDate, @Size(max = 1000) String note) {
	}

	static final String OPT_PHONE = "^$|" + PHONE;

	record DocumentRequest(@NotNull UUID flatId,
			@NotNull @Pattern(regexp = "AADHAAR|PAN|PASSPORT|PHOTO|SIGNATURE|ID_PROOF|POLICE_VERIFICATION|OTHER") String docType,
			@NotBlank @Size(max = 300) String fileKey, @Size(max = 200) String fileName,
			@Pattern(regexp = "^$|[0-9A-Za-z]{4}", message = "Enter only the last 4 characters of the number") String idLast4) {
	}

	/** KYC: the tenant's own details (P2-RNT-04). */
	record ProfileRequest(@NotNull UUID flatId, @NotBlank @Size(max = 100) String name,
			@Pattern(regexp = OPT_PHONE, message = "Enter a 10-digit Indian mobile number") String phone,
			@Email @Size(max = 120) String email, @Size(max = 500) String permanentAddress, @Size(max = 100) String occupation,
			@Min(1) @Max(50) Integer membersCount, @Size(max = 100) String emergencyName,
			@Pattern(regexp = OPT_PHONE, message = "Enter a 10-digit Indian mobile number") String emergencyPhone,
			@Past LocalDate dateOfBirth, @Pattern(regexp = "^$|M|F|T") String gender,
			@Size(max = 120) String policeStation, @Size(max = 60) String policeVerificationRef) {
	}

	record Created(UUID id) {
	}

	private final InviteService invites;
	private final ResidentService residents;

	ResidentController(InviteService invites, ResidentService residents) {
		this.invites = invites;
		this.residents = residents;
	}

	/** P2-RES-02 / ADR-033: public. Name (case-sensitive) + mobile + PIN → a session for {@code auth.setSession}. */
	@PostMapping("/resident/login")
	ResidentLogin.Session login(@Valid @RequestBody LoginRequest r) {
		return invites.login(r.name(), r.phone(), r.pin());
	}

	/** P2-RES-02: after sign-in; 404 NO_INVITE = "Ask your owner for an invite". The app then refreshes its token. */
	@PostMapping("/resident/join")
	InviteService.Joined join(@AuthenticationPrincipal Jwt jwt) {
		return invites.join(jwt);
	}

	@PostMapping("/resident/family")
	@ResponseStatus(HttpStatus.CREATED)
	InviteService.InviteLink addFamily(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody FamilyRequest r) {
		return invites.addFamily(Tenant.resident(jwt), r.flatId(), r.name(), r.relation(), r.phone());
	}

	@DeleteMapping("/resident/family/{inviteId}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void removeFamily(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID inviteId) {
		invites.removeFamily(Tenant.resident(jwt), inviteId);
	}

	@PostMapping("/resident/complaints")
	@ResponseStatus(HttpStatus.CREATED)
	Created raise(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ComplaintRequest r) {
		return new Created(residents.raiseComplaint(Tenant.resident(jwt), r.flatId(), r.category(), r.title(), r.description(),
				r.preferredVisit(), r.photoKeys()));
	}

	@PostMapping("/resident/complaints/{id}/comments")
	@ResponseStatus(HttpStatus.CREATED)
	Created comment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CommentRequest r) {
		return new Created(residents.comment(Tenant.resident(jwt), id, r.body(), r.fileKeys()));
	}

	@PostMapping("/resident/complaints/{id}/rate")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void rate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RateRequest r) {
		residents.rate(Tenant.resident(jwt), id, r.fixed(), r.rating(), r.feedback());
	}

	@PostMapping("/resident/invoices/{id}/checkout")
	OnlinePaymentService.CheckoutOrder checkout(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestBody CheckoutRequest r) {
		return residents.checkout(Tenant.resident(jwt), id, r.amount());
	}

	@PostMapping("/resident/flats/{flatId}/checkout")
	OnlinePaymentService.CheckoutOrder checkoutDues(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID flatId, @RequestBody CheckoutRequest r) {
		return residents.checkoutDues(Tenant.resident(jwt), flatId, r.amount());
	}

	@PostMapping("/resident/flats/{flatId}/verify")
	ResidentService.Receipt verifyDues(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID flatId, @Valid @RequestBody VerifyRequest r) {
		return residents.verifyDues(Tenant.resident(jwt), flatId, r.orderId(), r.paymentId(), r.signature());
	}

	@PostMapping("/resident/leases/{leaseId}/deposit/checkout")
	OnlinePaymentService.CheckoutOrder checkoutDeposit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID leaseId) {
		return residents.checkoutDeposit(Tenant.resident(jwt), leaseId);
	}

	@PostMapping("/resident/leases/{leaseId}/deposit/verify")
	ResidentService.Receipt verifyDeposit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID leaseId, @Valid @RequestBody VerifyRequest r) {
		return residents.verifyDeposit(Tenant.resident(jwt), leaseId, r.orderId(), r.paymentId(), r.signature());
	}

	@PostMapping("/resident/invoices/{id}/verify")
	ResidentService.Receipt verify(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody VerifyRequest r) {
		return residents.verify(Tenant.resident(jwt), id, r.orderId(), r.paymentId(), r.signature());
	}

	@GetMapping("/resident/invoices/{id}/pdf")
	ResponseEntity<byte[]> invoicePdf(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		return pdf(residents.invoicePdf(Tenant.resident(jwt), id));
	}

	@GetMapping("/resident/payments/{id}/receipt")
	ResponseEntity<byte[]> receipt(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		return pdf(residents.receiptPdf(Tenant.resident(jwt), id));
	}

	@GetMapping("/resident/flats/{flatId}/receipts.zip")
	ResponseEntity<byte[]> receipts(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID flatId) {
		return ResponseEntity.ok().contentType(MediaType.parseMediaType("application/zip"))
			.body(residents.receiptsZip(Tenant.resident(jwt), flatId));
	}

	@PostMapping("/resident/lease-requests")
	@ResponseStatus(HttpStatus.CREATED)
	Created leaseRequest(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody LeaseChangeRequest r) {
		return new Created(residents.requestLeaseChange(Tenant.resident(jwt), r.flatId(), r.type(), r.requestedDate(), r.note()));
	}

	@PostMapping("/resident/documents")
	@ResponseStatus(HttpStatus.CREATED)
	Created document(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody DocumentRequest r) {
		return new Created(residents.uploadDocument(Tenant.resident(jwt), r.flatId(), r.docType(), r.fileKey(), r.fileName(), r.idLast4()));
	}

	@PostMapping("/resident/profile")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void profile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProfileRequest r) {
		residents.updateProfile(Tenant.resident(jwt), r.flatId(), new OccupantService.ResidentProfile(r.name(), r.phone(), r.email(),
				r.permanentAddress(), r.occupation(), r.membersCount(), r.emergencyName(), r.emergencyPhone(), r.dateOfBirth(), r.gender(),
				r.policeStation(), r.policeVerificationRef()));
	}

	@GetMapping("/resident/owner")
	ResidentService.Owner owner(@AuthenticationPrincipal Jwt jwt) {
		return residents.owner(Tenant.resident(jwt));
	}

	@GetMapping("/resident/files")
	Map<String, String> file(@AuthenticationPrincipal Jwt jwt, @RequestParam String key) {
		return Map.of("url", residents.fileUrl(Tenant.resident(jwt), key));
	}

	@PostMapping("/resident/notices/{id}/read")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void noticeRead(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		residents.markNoticeRead(Tenant.resident(jwt), id);
	}

	@PostMapping("/resident/delete-account")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void deleteAccount(@AuthenticationPrincipal Jwt jwt) {
		residents.deleteAccount(Tenant.resident(jwt));
	}

	/** P2-RNT-03: mark one ({@code ?id=}) or all of the caller's notifications read. Any signed-in user. */
	@PostMapping("/notifications/read")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void notificationsRead(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) UUID id) {
		residents.markNotificationsRead(UUID.fromString(jwt.getSubject()), id);
	}

	private static ResponseEntity<byte[]> pdf(byte[] bytes) {
		return ResponseEntity.ok().contentType(MediaType.APPLICATION_PDF).body(bytes);
	}

}
