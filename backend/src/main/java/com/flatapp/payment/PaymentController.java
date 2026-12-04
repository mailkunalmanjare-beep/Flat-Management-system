package com.flatapp.payment;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-PAY writes, receipts, move-out. Payment history reads the Data API. */
@RestController
@RequestMapping("/api/v1")
class PaymentController {

	record PaymentRequest(
			UUID invoiceId,
			@NotNull @DecimalMin("0.01") @DecimalMax("100000000") BigDecimal amount,
			@NotNull @Pattern(regexp = "CASH|UPI|CHEQUE|BANK") String mode,
			@Size(max = 80) String reference,
			LocalDate paidOn,
			@Size(max = 300) String note) {
	}

	record ReverseRequest(@NotBlank @Size(min = 3, max = 300) String reason) {
	}

	record MoveOutRequest(@NotNull LocalDate endDate, @NotNull @Pattern(regexp = "CASH|UPI|CHEQUE|BANK") String refundMode) {
	}

	private final PaymentService service;

	PaymentController(PaymentService service) {
		this.service = service;
	}

	/** P1-PAY-01..03. Send an {@code Idempotency-Key} so a double click records one payment. */
	@PostMapping("/payments")
	@ResponseStatus(HttpStatus.CREATED)
	PaymentService.PaymentInfo record(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PaymentRequest req,
			@RequestHeader(name = "Idempotency-Key", required = false) @Size(max = 100) String key) {
		if (req.invoiceId() == null) {
			throw new com.flatapp.common.ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose an invoice", "invoiceId");
		}
		return service.recordInvoicePayment(Tenant.admin(jwt), req, key);
	}

	/** P1-PAY-07. */
	@PostMapping("/leases/{leaseId}/deposit-payments")
	@ResponseStatus(HttpStatus.CREATED)
	PaymentService.PaymentInfo deposit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID leaseId,
			@Valid @RequestBody PaymentRequest req, @RequestHeader(name = "Idempotency-Key", required = false) String key) {
		return service.recordDeposit(Tenant.admin(jwt), leaseId, req, key);
	}

	/** P1-PAY-08. */
	@PostMapping("/payments/{id}/reverse")
	@ResponseStatus(HttpStatus.CREATED)
	PaymentService.PaymentInfo reverse(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ReverseRequest req) {
		return service.reverse(Tenant.admin(jwt), id, req.reason());
	}

	@GetMapping("/payments/{id}/receipt")
	ResponseEntity<byte[]> receipt(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant t = Tenant.admin(jwt);
		var p = service.payment(t.orgId(), id);
		return pdf(service.receiptPdf(t.orgId(), id), p.receiptNo() == null ? "receipt" : p.receiptNo());
	}

	/** P1-OCC-06. */
	@PostMapping("/leases/{leaseId}/move-out")
	PaymentService.Settlement moveOut(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID leaseId,
			@Valid @RequestBody MoveOutRequest req) {
		return service.moveOut(Tenant.admin(jwt), leaseId, req.endDate(), req.refundMode());
	}

	@GetMapping("/leases/{leaseId}/settlement")
	ResponseEntity<byte[]> settlement(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID leaseId) {
		return pdf(service.settlementPdf(Tenant.admin(jwt), leaseId), "settlement");
	}

	static ResponseEntity<byte[]> pdf(byte[] bytes, String name) {
		return ResponseEntity.ok()
			.contentType(MediaType.APPLICATION_PDF)
			.header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=\"" + name.replace('/', '-') + ".pdf\"")
			.body(bytes);
	}

}
