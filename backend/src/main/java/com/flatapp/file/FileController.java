package com.flatapp.file;

import java.util.Map;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Positive;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** {@code POST /files/upload-url}, {@code GET /files/download-url} (architecture.md §11). */
@RestController
@RequestMapping("/api/v1/files")
class FileController {

	record UploadRequest(@NotBlank String kind, @NotBlank String contentType, @Positive long size) {
	}

	private final FileService files;

	FileController(FileService files) {
		this.files = files;
	}

	@PostMapping("/upload-url")
	FileService.UploadUrl uploadUrl(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody UploadRequest req) {
		return files.uploadUrl(Tenant.of(jwt).orgId(), req.kind(), req.contentType(), req.size());
	}

	@GetMapping("/download-url")
	Map<String, String> downloadUrl(@AuthenticationPrincipal Jwt jwt, @RequestParam String key) {
		// ponytail: any user of the org may read the org's files; residents get a per-flat check in Phase 2.
		return Map.of("url", files.downloadUrl(Tenant.admin(jwt).orgId(), key));
	}

}
