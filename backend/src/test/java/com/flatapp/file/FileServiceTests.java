package com.flatapp.file;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.common.ApiException;

import tools.jackson.databind.json.JsonMapper;

class FileServiceTests {

	final UUID org = UUID.randomUUID();

	static String code(Throwable e) {
		return ((ApiException) e).code();
	}

	@Test
	void keysArePrefixedWithTheOrg() {
		String key = FileService.newKey(org, "documents", "application/pdf", 1000);
		assertThat(key).startsWith("documents/" + org + "/").endsWith(".pdf");
		assertThat(FileService.belongsTo(org, key)).isTrue();
	}

	@Test
	void otherOrgsKeysAreNotFound() {
		var files = new FileService(JsonMapper.builder().build(), "https://x.supabase.co", "secret", "files");
		String other = "documents/" + UUID.randomUUID() + "/x.pdf";
		assertThatThrownBy(() -> files.downloadUrl(org, other)).satisfies(e -> assertThat(code(e)).isEqualTo("NOT_FOUND"));
		assertThat(FileService.belongsTo(org, "documents/" + org + "/../x.pdf")).isFalse();
	}

	@Test
	void sizeAndTypeLimits() {
		assertThatThrownBy(() -> FileService.newKey(org, "documents", "image/png", 6L * 1024 * 1024))
			.satisfies(e -> assertThat(code(e)).isEqualTo("FILE_TOO_LARGE"));
		assertThatThrownBy(() -> FileService.newKey(org, "documents", "application/zip", 10))
			.satisfies(e -> assertThat(code(e)).isEqualTo("FILE_TYPE_NOT_ALLOWED"));
		assertThat(FileService.newKey(org, "documents", "application/pdf", 9L * 1024 * 1024)).endsWith(".pdf");
	}

	@Test
	void unconfiguredStorageSays503() {
		var none = new FileService(JsonMapper.builder().build(), "https://x.supabase.co", "", "files");
		assertThatThrownBy(() -> none.uploadUrl(org, "documents", "application/pdf", 10))
			.satisfies(e -> assertThat(code(e)).isEqualTo("FILES_NOT_CONFIGURED"));
	}

}
