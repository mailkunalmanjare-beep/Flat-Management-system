package com.flatapp.payment;

import java.util.List;
import java.util.UUID;

import jakarta.validation.constraints.Pattern;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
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

	/** Public (SecurityConfig): authenticated by the HMAC signature instead of a JWT. */
	@PostMapping("/webhooks/razorpay")
	void webhook(@RequestBody String body, @RequestHeader(name = "X-Razorpay-Signature", required = false) String signature) {
		service.webhook(body, signature);
	}

}
