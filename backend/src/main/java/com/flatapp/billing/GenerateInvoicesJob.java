package com.flatapp.billing;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import com.flatapp.queue.JobHandler;

import tools.jackson.databind.JsonNode;

/** Cron "invoice-generation" (00:30 IST) → jobs queue → here (P1-BILL-03). */
@Component
class GenerateInvoicesJob implements JobHandler {

	private static final Logger log = LoggerFactory.getLogger(GenerateInvoicesJob.class);

	private final BillingService billing;

	GenerateInvoicesJob(BillingService billing) {
		this.billing = billing;
	}

	@Override
	public String type() {
		return "GENERATE_INVOICES";
	}

	@Override
	public void handle(JsonNode message) {
		var r = billing.generateDue();
		log.info("Invoice generation: {} created, {} already billed, {} errors", r.created(), r.alreadyBilled(), r.errors().size());
		if (!r.errors().isEmpty()) {
			// PRD §10: alert on invoice job failure. Retrying is safe (idempotent) and lands in the DLQ after 5 tries.
			throw new IllegalStateException("Invoice generation had " + r.errors().size() + " errors: " + r.errors());
		}
	}

}
