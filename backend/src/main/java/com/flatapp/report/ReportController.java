package com.flatapp.report;

import java.time.LocalDate;
import java.util.UUID;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Money;
import com.flatapp.common.Tenant;

/** P1-RPT-03/04: GET /api/v1/reports/{collection|dues|expenses|income-expense|ledger}?from&to&propertyId&flatId&format=json|xlsx|pdf */
@RestController
@RequestMapping("/api/v1/reports")
class ReportController {

	private final ReportService reports;

	ReportController(ReportService reports) {
		this.reports = reports;
	}

	@GetMapping("/{name}")
	ResponseEntity<?> report(@AuthenticationPrincipal Jwt jwt, @PathVariable String name,
			@RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
			@RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
			@RequestParam(required = false) UUID propertyId, @RequestParam(required = false) UUID flatId,
			@RequestParam(defaultValue = "json") String format) {
		Tenant t = Tenant.admin(jwt);
		var r = reports.run(t.orgId(), name, from, to, propertyId, flatId);
		String period = Money.date(from) + " – " + Money.date(to);
		String file = name + "-" + from + "-" + to;
		return switch (format) {
			case "xlsx" -> ResponseEntity.ok()
				.contentType(MediaType.parseMediaType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"))
				.header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + file + ".xlsx\"")
				.body(reports.xlsx(r, name, period));
			case "pdf" -> ResponseEntity.ok()
				.contentType(MediaType.APPLICATION_PDF)
				.header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + file + ".pdf\"")
				.body(reports.pdf(t.orgId(), r, name, period));
			default -> ResponseEntity.ok(r);
		};
	}

}
