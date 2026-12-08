package com.flatapp.payment;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

import tools.jackson.databind.json.JsonMapper;

/** Spring must be able to build the reader (two constructors: the test seam must not confuse it). */
class ScreenshotReaderWiringTests {

	@Test
	void springBuildsTheReader() {
		new ApplicationContextRunner().withBean(JsonMapper.class, () -> JsonMapper.builder().build())
			.withBean(ScreenshotReader.class)
			.withPropertyValues("app.openai.api-key=sk-test")
			.run(ctx -> {
				assertThat(ctx).hasNotFailed();
				assertThat(ctx.getBean(ScreenshotReader.class).enabled()).isTrue();
			});
	}

}
