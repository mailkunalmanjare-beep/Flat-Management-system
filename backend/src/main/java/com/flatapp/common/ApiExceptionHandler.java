package com.flatapp.common;

import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.validation.FieldError;
import org.springframework.web.ErrorResponse;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Turns every exception thrown by a controller into an {@link ApiError}. */
@RestControllerAdvice
class ApiExceptionHandler {

	private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

	@ExceptionHandler
	ResponseEntity<ApiError> business(ApiException e) {
		return body(e.status(), e.code(), e.getMessage(), e.field());
	}

	@ExceptionHandler
	ResponseEntity<ApiError> validation(MethodArgumentNotValidException e) {
		FieldError f = e.getBindingResult().getFieldError();
		String message = f != null ? f.getDefaultMessage() : "Invalid request";
		return body(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", message, f != null ? f.getField() : null);
	}

	/** Thrown by method security inside controllers; must not fall into the 500 handler below. */
	@ExceptionHandler
	ResponseEntity<ApiError> forbidden(AccessDeniedException e) {
		return body(HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this action", null);
	}

	@ExceptionHandler
	ResponseEntity<ApiError> other(Exception e) {
		// Spring's own errors (404 no route, 405, 415, bad JSON, ResponseStatusException) carry their status.
		if (e instanceof ErrorResponse er) {
			HttpStatusCode status = er.getStatusCode();
			HttpStatus known = HttpStatus.resolve(status.value());
			return body(status, known != null ? known.name() : "HTTP_" + status.value(), er.getBody().getDetail(), null);
		}

		String traceId = UUID.randomUUID().toString();
		log.error("Unhandled error traceId={}", traceId, e);
		// Never leak exception text to the client.
		return ResponseEntity.internalServerError()
			.body(new ApiError("INTERNAL_ERROR", "Something went wrong. Please try again.", null, traceId));
	}

	private static ResponseEntity<ApiError> body(HttpStatusCode status, String code, String message, String field) {
		String traceId = UUID.randomUUID().toString();
		log.info("{} {} traceId={}", status.value(), code, traceId);
		return ResponseEntity.status(status).body(new ApiError(code, message, field, traceId));
	}

}
