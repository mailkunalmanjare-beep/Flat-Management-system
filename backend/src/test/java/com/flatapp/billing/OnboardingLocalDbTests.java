package com.flatapp.billing;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.Map;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Tenant;
import com.flatapp.occupant.OccupantService;
import com.flatapp.payment.PaymentService;

/**
 * Add occupant → lease → first bill → online payment, on the real schema. These commit, so they run only against a
 * LOCAL database (supabase start + seed; `supabase db reset` cleans up), never the hosted one.
 */
@SpringBootTest(properties = "spring.task.scheduling.enabled=false")
@EnabledIfEnvironmentVariable(named = "DB_URL", matches = ".*(localhost|127[.]0[.]0[.]1).*")
class OnboardingLocalDbTests {

	@Autowired
	OccupantService occupants;

	@Autowired
	BillingService billing;

	@Autowired
	PaymentService payments;

	@Autowired
	JdbcClient db;

	Tenant owner(UUID org) {
		UUID user = db.sql("select id from users where org_id = ? and role = 'OWNER_ADMIN' limit 1").param(org).query(UUID.class).single();
		return new Tenant(org, user, "OWNER_ADMIN");
	}

	OccupantService.OnboardRequest request(UUID flat, String name, LocalDate start) {
		return new OccupantService.OnboardRequest(flat, name, "+919812300001", null, start, null,
				new BigDecimal("13500.00"), new BigDecimal("27000.00"), 5, 3);
	}

	@Test
	void addOccupantRollsBackFullyWhenTheLeaseFails() {
		Map<String, Object> f = db.sql("select org_id, flat_id from leases where status = 'ACTIVE' and deleted_at is null limit 1").query().singleRow();
		UUID org = (UUID) f.get("org_id"), flat = (UUID) f.get("flat_id");
		String name = "Rollback " + UUID.randomUUID();

		assertThatThrownBy(() -> occupants.onboard(owner(org), request(flat, name, Money.today())))
			.isInstanceOf(ApiException.class).hasMessageContaining("active lease");

		assertThat(db.sql("select count(*) from occupants where name = ?").param(name).query(Integer.class).single()).isZero();
	}

	@Test
	void firstBillPlusNightlyJobMakeOneInvoiceAndOneWebhookTwiceIsOnePayment() {
		Map<String, Object> f = db.sql("""
				select f.org_id, f.id from flats f where f.status = 'VACANT' and f.deleted_at is null
				   and not exists (select 1 from leases l where l.flat_id = f.id and l.status = 'ACTIVE') limit 1""").query().singleRow();
		UUID org = (UUID) f.get("org_id"), flat = (UUID) f.get("id");
		LocalDate today = Money.today();

		var made = occupants.onboard(owner(org), request(flat, "First bill " + UUID.randomUUID(), today.withDayOfMonth(1)));
		String period = YearMonth.from(today).toString();
		billing.generate(org, null, YearMonth.from(today), null, null); // the nightly job / "Generate now" after it
		assertThat(db.sql("select count(*) from invoices where flat_id = ? and period = ? and kind = 'MONTHLY'").params(flat, period)
			.query(Integer.class).single()).isEqualTo(1);

		UUID invoice = db.sql("select id from invoices where flat_id = ? and period = ? and kind = 'MONTHLY'").params(flat, period)
			.query(UUID.class).single();
		String pay = "pay_test_" + UUID.randomUUID().toString().substring(0, 12);
		payments.recordOnline(org, invoice, new BigDecimal("1000.00"), pay); // webhook
		payments.recordOnline(org, invoice, new BigDecimal("1000.00"), pay); // the same webhook again / verify
		assertThat(db.sql("select count(*) from payments where gateway_payment_id = ?").param(pay).query(Integer.class).single()).isEqualTo(1);
		assertThat(db.sql("select status from invoices where id = ?").param(invoice).query(String.class).single()).isIn("PARTIAL", "OVERDUE");

		UUID deposit = db.sql("select id from deposits where lease_id = ?").param(made.leaseId()).query(UUID.class).single();
		String dep = "pay_test_" + UUID.randomUUID().toString().substring(0, 12);
		payments.recordOnlineDeposit(org, deposit, made.leaseId(), new BigDecimal("27000.00"), dep);
		payments.recordOnlineDeposit(org, deposit, made.leaseId(), new BigDecimal("27000.00"), dep);
		assertThat(db.sql("select count(*) from payments where gateway_payment_id = ?").param(dep).query(Integer.class).single()).isEqualTo(1);
		assertThat(db.sql("select received from deposits where id = ?").param(deposit).query(BigDecimal.class).single())
			.isEqualByComparingTo("27000.00");
		assertThat(db.sql("""
				insert into payments (org_id, deposit_id, type, amount, mode, source, gateway_payment_id)
				select org_id, id, 'DEPOSIT', 1, 'ONLINE', 'RAZORPAY', ? from deposits where id = ? on conflict do nothing""")
			.params(dep, deposit).update()).as("payments_gateway_deposit_uq").isZero();
	}

}
