package com.flatapp.resident;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.regex.Pattern;

import org.junit.jupiter.api.Test;

/** Every notifyUser(..) type in the code must pass the database's notifications_type_check (a wrong one rolls back the whole action). */
class NotificationTypeTests {

	@Test
	void notifyTypesAreAllowedByTheDatabase() throws Exception {
		String sql = Files.readString(Path.of("../supabase/migrations/20261206090000_resident_app.sql"));
		var allowed = Pattern.compile("type text not null check \\(type in \\(([^)]*)\\)\\)").matcher(sql);
		assertThat(allowed.find()).isTrue();
		var types = Arrays.stream(allowed.group(1).split(",")).map(s -> s.trim().replace("'", "")).toList();

		String code = Files.readString(Path.of("src/main/java/com/flatapp/resident/ResidentService.java"));
		var used = Pattern.compile("notifyUser\\(.*?, \"([A-Z_]+)\",").matcher(code);
		int n = 0;
		while (used.find()) {
			assertThat(types).contains(used.group(1));
			n++;
		}
		assertThat(n).isGreaterThanOrEqualTo(2);
	}
}
