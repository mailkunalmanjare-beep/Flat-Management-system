package com.flatapp.file;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import com.flatapp.common.ApiException;

import tools.jackson.databind.json.JsonMapper;

/**
 * Supabase Storage signed URLs (ADR-024, replaces R2). One private bucket; apps PUT/GET files directly with
 * short-lived signed URLs that only Spring can issue (secret key). The database stores only the key
 * {@code {kind}/{org_id}/{uuid}.{ext}}, so the org prefix of a key is what proves who may read it.
 */
@Service
public class FileService {

	/** What may be uploaded, per kind. */
	public static final Map<String, String> KINDS = Map.of(
			"documents", "occupant documents", "complaints", "complaint photos", "expenses", "expense bills",
			"profiles", "profile photos", "logos", "logos", "proofs", "payment screenshots", "qr", "UPI QR codes",
			"police", "police verification files", "agreements", "rent agreement files");

	static final Map<String, String> TYPES = Map.of("application/pdf", "pdf", "image/jpeg", "jpg", "image/png", "png");

	static final long MAX_PDF = 10L * 1024 * 1024;

	static final long MAX_IMAGE = 5L * 1024 * 1024;

	public record UploadUrl(String key, String url, Map<String, String> headers) {
	}

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final JsonMapper json;
	private final String storage, secretKey, bucket;

	FileService(JsonMapper json, @Value("${app.supabase.url}") String supabaseUrl, @Value("${app.supabase.secret-key}") String secretKey,
			@Value("${app.storage.bucket:files}") String bucket) {
		this.json = json;
		this.storage = supabaseUrl.replaceAll("/+$", "") + "/storage/v1";
		this.secretKey = secretKey;
		this.bucket = bucket;
	}

	/** Checks kind, type and size (P1-OCC-04 AC: PDF ≤ 10 MB, image ≤ 5 MB) and returns a new org-scoped key. */
	static String newKey(UUID orgId, String kind, String contentType, long size) {
		if (!KINDS.containsKey(kind)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Unknown file kind", "kind");
		}
		String ext = TYPES.get(contentType);
		if (ext == null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "FILE_TYPE_NOT_ALLOWED", "Upload a PDF, JPG or PNG file", "contentType");
		}
		long max = "pdf".equals(ext) ? MAX_PDF : MAX_IMAGE;
		if (size <= 0 || size > max) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "FILE_TOO_LARGE",
					"The file is too large. PDFs can be up to 10 MB, images up to 5 MB.", "size");
		}
		return kind + "/" + orgId + "/" + UUID.randomUUID() + "." + ext;
	}

	/**
	 * Signed upload URL (valid 2 h, one use). The app PUTs the bytes to it with the Content-Type.
	 * ponytail: the 5 MB image limit is checked on the declared size; the bucket enforces 10 MB and the
	 * allowed types on the real upload. Read back object size if someone ever lies about it.
	 */
	public UploadUrl uploadUrl(UUID orgId, String kind, String contentType, long size) {
		String key = newKey(orgId, kind, contentType, size);
		String path = post("/object/upload/sign/" + bucket + "/" + key, "{}").path("url").asString();
		return new UploadUrl(key, storage + path, Map.of("Content-Type", contentType));
	}

	/** 15-minute signed GET; a key outside the caller's org is a 404 (rule 3). */
	public String downloadUrl(UUID orgId, String key) {
		if (!belongsTo(orgId, key)) {
			throw ApiException.notFound("File");
		}
		return storage + post("/object/sign/" + bucket + "/" + key, "{\"expiresIn\":900}").path("signedURL").asString();
	}

	/** The stored bytes (server-side use, e.g. reading an Aadhaar QR); a key outside the caller's org is a 404. */
	public byte[] read(UUID orgId, String key) {
		if (!belongsTo(orgId, key)) {
			throw ApiException.notFound("File");
		}
		try {
			var res = http.send(HttpRequest.newBuilder(URI.create(storage + "/object/authenticated/" + bucket + "/" + key))
				.timeout(Duration.ofSeconds(20)).header("apikey", secretKey).header("Authorization", "Bearer " + secretKey).GET().build(),
					HttpResponse.BodyHandlers.ofByteArray());
			if (res.statusCode() / 100 != 2) {
				throw ApiException.notFound("File");
			}
			return res.body();
		}
		catch (ApiException e) {
			throw e;
		}
		catch (Exception e) {
			throw new ApiException(HttpStatus.BAD_GATEWAY, "STORAGE_ERROR", "File storage did not respond. Try again.");
		}
	}

	/** True when the key was issued for this org ("{kind}/{org}/…"). */
	public static boolean belongsTo(UUID orgId, String key) {
		if (key == null || key.contains("..")) {
			return false;
		}
		String[] parts = key.split("/");
		return parts.length == 3 && KINDS.containsKey(parts[0]) && parts[1].equals(orgId.toString());
	}

	private tools.jackson.databind.JsonNode post(String path, String body) {
		if (secretKey.isBlank()) {
			throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "FILES_NOT_CONFIGURED",
					"File storage is not set up yet. Ask the operator to add the Supabase secret key.");
		}
		try {
			var res = http.send(HttpRequest.newBuilder(URI.create(storage + path))
				.timeout(Duration.ofSeconds(15))
				.header("apikey", secretKey)
				.header("Content-Type", "application/json")
				.POST(HttpRequest.BodyPublishers.ofString(body))
				.build(), HttpResponse.BodyHandlers.ofString());
			if (res.statusCode() == 404) {
				throw ApiException.notFound("File");
			}
			if (res.statusCode() / 100 != 2) {
				throw new IllegalStateException("Storage " + res.statusCode() + ": " + res.body());
			}
			return json.readTree(res.body());
		}
		catch (ApiException e) {
			throw e;
		}
		catch (Exception e) {
			throw new ApiException(HttpStatus.BAD_GATEWAY, "STORAGE_ERROR", "File storage did not respond. Try again.");
		}
	}

}
