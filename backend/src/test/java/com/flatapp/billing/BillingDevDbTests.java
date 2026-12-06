package com.flatapp.billing;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.YearMonth;
import java.util.Map;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.transaction.annotation.Transactional;

/** P1-BILL-03 on the real schema: the bill job run twice in a month makes one bill per lease. Rolls back. */
@SpringBootTest(properties = "spring.task.scheduling.enabled=false")
@EnabledIfEnvironmentVariable(named = "DB_URL", matches = ".+")
@Transactional
class BillingDevDbTests {

	@Autowired
	BillingService billing;

	@Autowired
	JdbcClient db;

	@Test
	void billJobTwiceInAMonthMakesOneInvoice() {
		Map<String, Object> l = db.sql("""
				select org_id, flat_id from leases where status = 'ACTIVE' and deleted_at is null
				   and start_date <= date '2027-01-01' and (end_date is null or end_date >= date '2027-01-31') limit 1""")
			.query().singleRow();
		UUID org = (UUID) l.get("org_id"), flat = (UUID) l.get("flat_id");
		YearMonth jan = YearMonth.of(2027, 1);

		var first = billing.generate(org, null, jan, null, null);
		var second = billing.generate(org, null, jan, null, null);

		assertThat(first.errors()).isEmpty();
		assertThat(second.created()).isZero();
		assertThat(second.alreadyBilled()).isEqualTo(first.created() + first.alreadyBilled());
		assertThat(db.sql("select count(*) from invoices where flat_id = ? and period = '2027-01' and kind = 'MONTHLY'").param(flat)
			.query(Integer.class).single()).isEqualTo(1);
		assertThat(db.sql("select count(*) from invoices i join leases le on le.id = i.lease_id where i.flat_id = ? and i.period = '2027-01'"
				+ " and i.due_date = make_date(2027, 1, le.due_day) and i.grace_days = le.grace_days").param(flat)
			.query(Integer.class).single()).as("due date and grace come from the lease").isEqualTo(1);
	}

}
