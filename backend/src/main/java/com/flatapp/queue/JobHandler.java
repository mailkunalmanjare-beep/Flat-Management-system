package com.flatapp.queue;

import tools.jackson.databind.JsonNode;

/**
 * Handles one message type from a Supabase Queue, e.g. {@code GENERATE_INVOICES} (architecture.md §9).
 * Throwing = retry later (message becomes visible again after 60 s); after 5 tries it goes to the DLQ.
 */
public interface JobHandler {

	/** The {@code type} field of the message this handler takes. */
	String type();

	void handle(JsonNode message);

}
