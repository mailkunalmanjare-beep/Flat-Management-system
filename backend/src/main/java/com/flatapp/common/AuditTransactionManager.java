package com.flatapp.common;

import jakarta.persistence.EntityManagerFactory;

import org.hibernate.Session;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.orm.jpa.EntityManagerHolder;
import org.springframework.orm.jpa.JpaTransactionManager;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Tells the database who is writing: every transaction started for a signed-in request runs
 * {@code set_config('app.user_id', <sub>, true)}, which the {@code audit_trigger()} records (P1-SET-04).
 * Background jobs have no user, so their audit rows fall back to the row's {@code created_by}.
 */
@Configuration
class AuditTransactionManager {

	@Bean
	PlatformTransactionManager transactionManager(EntityManagerFactory emf) {
		return new JpaTransactionManager(emf) {
			@Override
			protected void doBegin(Object transaction, TransactionDefinition definition) {
				super.doBegin(transaction, definition);
				Authentication auth = SecurityContextHolder.getContext().getAuthentication();
				if (definition.isReadOnly() || auth == null || !(auth.getPrincipal() instanceof Jwt jwt)) {
					return;
				}
				var holder = (EntityManagerHolder) TransactionSynchronizationManager.getResource(emf);
				if (holder != null) {
					holder.getEntityManager().unwrap(Session.class).doWork(c -> {
						try (var ps = c.prepareStatement("select set_config('app.user_id', ?, true)")) {
							ps.setString(1, jwt.getSubject());
							ps.execute();
						}
					});
				}
			}
		};
	}

}
