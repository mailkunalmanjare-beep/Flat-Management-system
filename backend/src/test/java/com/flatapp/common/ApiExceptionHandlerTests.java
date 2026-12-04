package com.flatapp.common;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@WebMvcTest(ApiExceptionHandlerTests.Probe.class)
@AutoConfigureMockMvc(addFilters = false) // security is tested in SecurityConfigTests
@Import(ApiExceptionHandlerTests.Probe.class)
class ApiExceptionHandlerTests {

	@Autowired
	MockMvc mvc;

	@Test
	void businessError() throws Exception {
		mvc.perform(get("/probe/business"))
			.andExpect(status().isUnprocessableContent())
			.andExpect(jsonPath("$.code").value("AMOUNT_EXCEEDS_DUE"))
			.andExpect(jsonPath("$.field").value("amount"))
			.andExpect(jsonPath("$.traceId").isNotEmpty());
	}

	@Test
	void validationError() throws Exception {
		mvc.perform(post("/probe/validate").contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"\"}"))
			.andExpect(status().isBadRequest())
			.andExpect(jsonPath("$.code").value("VALIDATION_FAILED"))
			.andExpect(jsonPath("$.field").value("name"));
	}

	@Test
	void unknownRoute() throws Exception {
		mvc.perform(get("/nope")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NOT_FOUND"));
	}

	@Test
	void unexpectedErrorHidesDetails() throws Exception {
		mvc.perform(get("/probe/crash"))
			.andExpect(status().isInternalServerError())
			.andExpect(jsonPath("$.code").value("INTERNAL_ERROR"))
			.andExpect(jsonPath("$.message").value("Something went wrong. Please try again."));
	}

	@RestController
	static class Probe {

		record Body(@NotBlank String name) {
		}

		@GetMapping("/probe/business")
		void business() {
			throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "AMOUNT_EXCEEDS_DUE", "Amount is more than due", "amount");
		}

		@PostMapping("/probe/validate")
		void validate(@Valid @RequestBody Body body) {
		}

		@GetMapping("/probe/crash")
		void crash() {
			throw new IllegalStateException("db password is hunter2");
		}

	}

}
