package com.flatapp.payment;

import java.math.BigDecimal;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** ADR-037: UPI screenshot payments — resident sends, owner approves or rejects. */
@RestController
@RequestMapping("/api/v1")
class PaymentProofController {

	record ProofRequest(UUID invoiceId, UUID leaseId,
			@NotNull @DecimalMin("1") @DecimalMax("100000000") BigDecimal amount,
			@NotNull @Pattern(regexp = "[0-9]{12}", message = "The UTR is the 12-digit number in your UPI app") String utr,
			@NotBlank @Size(max = 200) String fileKey) {
	}

	record ReadRequest(@NotBlank @Size(max = 200) String fileKey) {
	}

	record RejectRequest(@NotBlank @Size(max = 300) String reason) {
	}

	record QrRequest(@Size(max = 200) String key) {
	}

	record Created(UUID id) {
	}

	private final PaymentProofService proofs;

	PaymentProofController(PaymentProofService proofs) {
		this.proofs = proofs;
	}

	@PostMapping("/resident/payment-proofs")
	@ResponseStatus(HttpStatus.CREATED)
	Created submit(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProofRequest r) {
		return new Created(proofs.submit(Tenant.resident(jwt), r.invoiceId(), r.leaseId(), r.amount(), r.utr(), r.fileKey()));
	}

	/** ADR-038: what the screenshot shows, to fill the form (advisory; ok=false when it can't be read). */
	@PostMapping("/resident/payment-proofs/read")
	ScreenshotReader.Read read(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ReadRequest r) {
		return proofs.readScreenshot(Tenant.resident(jwt), r.fileKey());
	}

	@PostMapping("/payment-proofs/{id}/approve")
	PaymentService.PaymentInfo approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		return proofs.approve(Tenant.admin(jwt), id);
	}

	@PostMapping("/payment-proofs/{id}/reject")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RejectRequest r) {
		proofs.reject(Tenant.admin(jwt), id, r.reason());
	}

	@PutMapping("/settings/upi-qr")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void upiQr(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody QrRequest r) {
		proofs.setUpiQr(Tenant.owner(jwt), r.key() == null || r.key().isBlank() ? null : r.key());
	}

}
