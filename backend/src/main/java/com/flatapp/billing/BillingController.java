package com.flatapp.billing;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-BILL writes and the invoice PDF. Invoice lists and detail read the Data API. */
@RestController
@RequestMapping("/api/v1")
class BillingController {

	static final String PERIOD = "^\\d{4}-(0[1-9]|1[0-2])$";

	record ChargeRequest(
			@NotNull UUID flatId,
			@NotNull @Pattern(regexp = "MAINTENANCE|WATER|ELECTRICITY|PARKING|OTHER") String chargeType,
			@NotNull @Pattern(regexp = "FIXED|PER_SQFT|PER_UNIT") String calc,
			@NotNull @DecimalMin("0") @DecimalMax("1000000") BigDecimal rate,
			@Size(max = 60) String label,
			@NotNull LocalDate activeFrom,
			LocalDate activeTo) {
	}

	record AdhocItem(
			@NotNull @Pattern(regexp = "RENT|MAINTENANCE|WATER|ELECTRICITY|PARKING|OTHER") String chargeType,
			@NotBlank @Size(max = 120) String description,
			@NotNull @DecimalMin(value = "0.001") @DecimalMax("100000") BigDecimal qty,
			@NotNull @DecimalMin("0") @DecimalMax("10000000") BigDecimal rate) {
	}

	record AdhocRequest(
			@NotNull UUID flatId,
			@NotNull LocalDate dueDate,
			@Pattern(regexp = PERIOD, message = "Use YYYY-MM") String period,
			@NotEmpty @Size(max = 30) List<@Valid AdhocItem> items) {
	}

	record GenerateRequest(UUID propertyId, @NotNull @Pattern(regexp = PERIOD, message = "Use YYYY-MM") String period) {
	}

	record CancelRequest(@NotBlank @Size(min = 3, max = 300) String reason) {
	}

	record Created(UUID id) {
	}

	private final BillingService service;

	BillingController(BillingService service) {
		this.service = service;
	}

	@PostMapping("/charges")
	@ResponseStatus(HttpStatus.CREATED)
	BillingService.SavedCharge createCharge(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ChargeRequest req) {
		return service.saveCharge(Tenant.admin(jwt), null, req); // ADR-040: billedNow = months billed at once
	}

	@PutMapping("/charges/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void updateCharge(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ChargeRequest req) {
		service.saveCharge(Tenant.admin(jwt), id, req);
	}

	@DeleteMapping("/charges/{id}")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void removeCharge(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		service.removeCharge(Tenant.admin(jwt), id);
	}

	/** P1-BILL-11. */
	@PostMapping("/invoices/generate")
	BillingService.GenerateResult generate(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody GenerateRequest req) {
		return service.generateNow(Tenant.admin(jwt), req.propertyId(), YearMonth.parse(req.period()));
	}

	/** P1-BILL-05. */
	@PostMapping("/invoices")
	@ResponseStatus(HttpStatus.CREATED)
	Created createAdhoc(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AdhocRequest req) {
		return new Created(service.createAdhoc(Tenant.admin(jwt), req));
	}

	/** P1-BILL-10. */
	@PostMapping("/invoices/{id}/cancel")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CancelRequest req) {
		service.cancel(Tenant.admin(jwt), id, req.reason());
	}

	/** P1-BILL-09. */
	@GetMapping("/invoices/{id}/pdf")
	ResponseEntity<byte[]> pdf(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		Tenant t = Tenant.admin(jwt);
		var inv = service.invoice(t.orgId(), id);
		return pdfResponse(service.pdf(t.orgId(), id), inv.invoiceNo());
	}

	static ResponseEntity<byte[]> pdfResponse(byte[] pdf, String number) {
		return ResponseEntity.ok()
			.contentType(MediaType.APPLICATION_PDF)
			.header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=\"" + number.replace('/', '-') + ".pdf\"")
			.body(pdf);
	}

}
