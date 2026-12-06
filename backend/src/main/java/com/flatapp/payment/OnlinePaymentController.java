package com.flatapp.payment;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-PAY-04/05. */
@RestController
@RequestMapping("/api/v1")
class OnlinePaymentController {

	record LinkRequest(List<@Pattern(regexp = "SMS|WHATSAPP") String> sendBy) {
	}

	private final OnlinePaymentService service;

	OnlinePaymentController(OnlinePaymentService service) {
		this.service = service;
	}

	@PostMapping("/invoices/{id}/payment-link")
	@ResponseStatus(HttpStatus.CREATED)
	OnlinePaymentService.LinkInfo link(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestBody(required = false) LinkRequest req) {
		return service.createLink(Tenant.admin(jwt), id, req == null ? null : req.sendBy());
	}

	record RazorpayKeysRequest(@NotBlank @Pattern(regexp = "rzp_(test|live)_[A-Za-z0-9]+", message = "Starts with rzp_live_ or rzp_test_") String keyId,
			@NotBlank @Size(max = 200) String keySecret, @NotBlank @Size(max = 200) String webhookSecret) {
	}

	/**
	 * Public (SecurityConfig): authenticated by the HMAC signature instead of a JWT. One URL per organization, set by the
	 * owner in their own Razorpay dashboard (ADR-030).
	 */
	@PostMapping("/webhooks/razorpay/{orgId}")
	void webhook(@PathVariable UUID orgId, @RequestBody String body,
			@RequestHeader(name = "X-Razorpay-Signature", required = false) String signature) {
		service.webhook(orgId, body, signature);
	}

	/** Settings → Payments: is the owner's Razorpay connected (never returns the secrets). */
	@GetMapping("/settings/razorpay")
	RazorpayAccounts.Status razorpay(@AuthenticationPrincipal Jwt jwt) {
		return service.razorpayStatus(Tenant.admin(jwt).orgId());
	}

	@PutMapping("/settings/razorpay")
	RazorpayAccounts.Status connectRazorpay(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody RazorpayKeysRequest r) {
		return service.connectRazorpay(Tenant.owner(jwt).orgId(), r.keyId(), r.keySecret(), r.webhookSecret());
	}

}
