package com.flatapp.common;

/**
 * The one error shape every endpoint returns (architecture.md §7).
 *
 * @param code    stable machine code, e.g. {@code VALIDATION_FAILED}, {@code AMOUNT_EXCEEDS_DUE}
 * @param message text safe to show to the user
 * @param field   request field the error is about, or {@code null}
 * @param traceId id also written to the server log, so support can find the details
 */
public record ApiError(String code, String message, String field, String traceId) {
}
