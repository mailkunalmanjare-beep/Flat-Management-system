package com.flatapp.queue;

import java.util.List;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.flatapp.common.Tenant;

/** P1-OPS-04: failed background jobs (dead-letter queues) and retry. */
@RestController
@RequestMapping("/api/v1/ops/jobs")
class OpsJobsController {

	private final QueueService queues;

	OpsJobsController(QueueService queues) {
		this.queues = queues;
	}

	@GetMapping
	List<QueueService.DeadJob> failed(@AuthenticationPrincipal Jwt jwt) {
		Tenant.superAdmin(jwt);
		return queues.deadJobs();
	}

	@PostMapping("/{queue}/{id}/retry")
	@ResponseStatus(HttpStatus.NO_CONTENT)
	void retry(@AuthenticationPrincipal Jwt jwt, @PathVariable String queue, @PathVariable long id) {
		Tenant.superAdmin(jwt);
		queues.retry(queue, id);
	}

}
