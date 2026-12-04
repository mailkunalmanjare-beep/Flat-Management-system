package com.flatapp.notification;

import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Table {@code message_logs} (migration 0002c), P1-NOT-05. */
@Entity
@Table(name = "message_logs")
class MessageLog {

	@Id
	UUID id;

	@Column(name = "org_id", nullable = false, updatable = false)
	UUID orgId;

	@Column(nullable = false, updatable = false)
	String channel;

	@Column(nullable = false, updatable = false)
	String recipient;

	@Column(nullable = false, updatable = false)
	String template;

	String body;

	@Column(nullable = false)
	String status = "QUEUED";

	@Column(nullable = false)
	int attempts;

	@Column(name = "provider_msg_id")
	String providerMsgId;

	@Column(name = "related_type", updatable = false)
	String relatedType;

	@Column(name = "related_id", updatable = false)
	UUID relatedId;

	String error;

	protected MessageLog() {
	}

	MessageLog(UUID orgId, String channel, String recipient, String template, String body, String relatedType, UUID relatedId) {
		this.id = UUID.randomUUID();
		this.orgId = orgId;
		this.channel = channel;
		this.recipient = recipient;
		this.template = template;
		this.body = body;
		this.relatedType = relatedType;
		this.relatedId = relatedId;
	}

}
