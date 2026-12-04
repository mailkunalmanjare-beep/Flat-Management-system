package com.flatapp;

import org.junit.jupiter.api.Test;
import org.springframework.modulith.core.ApplicationModules;

/** Fails if one module reaches into another module's internals (architecture.md §7). */
class ModularityTests {

	@Test
	void modulesRespectBoundaries() {
		ApplicationModules.of(FlatappApplication.class).verify();
	}

}
