package com.flatapp.agreement;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.file.FileService;
import com.flatapp.resident.ResidentService;

/** ADR-044 end to end on the real schema: owner → tenant → operator. LOCAL database only; everything rolls back. */
@SpringBootTest(properties = "spring.task.scheduling.enabled=false")
@EnabledIfEnvironmentVariable(named = "DB_URL", matches = ".*(localhost|127[.]0[.]0[.]1).*")
@Transactional
class RentAgreementLocalDbTests {

	@Autowired
	RentAgreementService service;

	@Autowired
	ResidentService residents;

	@Autowired
	JdbcClient db;

	@MockitoBean
	FileService files; // no Storage calls

	final UUID org = UUID.randomUUID(), property = UUID.randomUUID(), flat = UUID.randomUUID(), occupant = UUID.randomUUID(),
			lease = UUID.randomUUID(), operator = UUID.randomUUID();

	Tenant owner, tenant, family;

	@BeforeEach
	void data() {
		db.sql("insert into organizations (id, name) values (?, 'Agreement test')").param(org).update();
		owner = user("OWNER_ADMIN");
		tenant = user("RESIDENT");
		family = user("RESIDENT");
		db.sql("insert into properties (id, org_id, name, city) values (?, ?, 'Sunrise', 'Pune')").params(property, org).update();
		db.sql("insert into flats (id, org_id, property_id, number, type, area_sqft) values (?, ?, ?, '101', '2BHK', 850.50)")
			.params(flat, org, property).update();
		db.sql("insert into occupants (id, org_id, flat_id, name, phone, kind) values (?, ?, ?, 'Asha Patil', '+919876543210', 'TENANT')")
			.params(occupant, org, flat).update();
		db.sql("insert into leases (id, org_id, flat_id, occupant_id, start_date, monthly_rent, deposit_amount, due_day, grace_days) values (?, ?, ?, ?, '2026-12-01', 15000, 50000, 5, 3)")
			.params(lease, org, flat, occupant).update();
		for (var link : java.util.Map.of(tenant, "PRIMARY", family, "FAMILY").entrySet()) {
			db.sql("insert into user_flats (org_id, user_id, flat_id, occupant_id, relation) values (?, ?, ?, ?, ?)")
				.params(org, link.getKey().userId(), flat, occupant, link.getValue()).update();
		}
	}

	private Tenant user(String role) {
		UUID id = UUID.randomUUID();
		db.sql("insert into auth.users (id, email) values (?, ?)").params(id, id + "@example.test").update();
		db.sql("insert into users (id, org_id, role, name, auth_method) values (?, ?, ?, ?, 'EMAIL')").params(id, org, role, role).update();
		return new Tenant(org, id, role);
	}

	private String key(String name) {
		return "agreements/" + org + "/" + name;
	}

	private AgreementForm.Person person(String name, String addressProof) {
		return new AgreementForm.Person(name, "+919876543210", "a@example.test", LocalDate.of(1990, 4, 1), null, "12 MG Road, Pune", "1234", "123F",
				key(name + "-aadhaar.pdf"), key(name + "-pan.pdf"), key(name + "-photo.jpg"), addressProof);
	}

	private AgreementForm.Witness witness(String name) {
		return new AgreementForm.Witness(name, "Pune", "+919800000000", "9876", key(name + ".pdf"), null);
	}

	private static AgreementForm.Terms terms(int rent) {
		return new AgreementForm.Terms(LocalDate.of(2026, 12, 1), LocalDate.of(2027, 10, 31), 11, BigDecimal.valueOf(rent), BigDecimal.valueOf(50000),
				"RESIDENTIAL", 6, 1, "INCLUDED", null);
	}

	private static void refused(String code, ThrowingCallable call) {
		assertThatThrownBy(call).isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo(code));
	}

	private String status(UUID id) {
		return db.sql("select status from rent_agreements where id = ?").param(id).query(String.class).single();
	}

	private UUID sent() {
		service.saveProfile(owner, new AgreementForm.Profile(person("Owner", null), witness("W1")));
		service.savePropertyDocs(owner, property, new AgreementForm.PropertyDocs("INDEX_II", key("index.pdf"), key("bill.pdf")));
		return service.create(owner, flat, terms(15000), null);
	}

	private AgreementForm.TenantPart tenantPart() {
		return new AgreementForm.TenantPart(person("Tenant", key("address.pdf")), witness("W2"));
	}

	@Test
	void ownerDetailsAreAskedOnceAndCopied() {
		var first = service.prefill(owner, flat);
		assertThat(first.areaSqft()).isEqualByComparingTo("850.50");
		assertThat(first.profile()).isNull();
		refused("OWNER_DETAILS_MISSING", () -> service.create(owner, flat, terms(15000), null));
		service.saveProfile(owner, new AgreementForm.Profile(person("Owner", null), witness("W1")));
		refused("PROPERTY_DOCS_MISSING", () -> service.create(owner, flat, terms(15000), null));

		UUID id = sent();
		refused("ALREADY_OPEN", () -> service.create(owner, flat, terms(15000), null));
		var again = service.prefill(owner, flat);
		assertThat(again.propertyDocs().path("proofType").asString()).isEqualTo("INDEX_II");
		assertThat(again.open().id()).isEqualTo(id);

		// a later change of the saved details does not touch what was sent
		service.saveProfile(owner, new AgreementForm.Profile(person("Renamed", null), witness("W1")));
		assertThat(service.prefill(owner, flat).open().ownerPart().path("owner").path("name").asString()).isEqualTo("Owner");

		Tenant stranger = new Tenant(UUID.randomUUID(), owner.userId(), "OWNER_ADMIN");
		refused("NOT_FOUND", () -> service.prefill(stranger, flat));
		refused("NOT_FOUND", () -> service.cancel(stranger, id));

		service.cancel(owner, id);
		assertThat(service.forResident(tenant, flat).agreement()).isNull();
		service.create(owner, flat, terms(15000), null); // a new one can start
	}

	@Test
	void tenantCompletesOperatorRejectsAndRegisters() {
		UUID id = sent();
		assertThat(db.sql("select count(*) from notifications where user_id = ? and type = 'AGREEMENT'").param(tenant.userId())
			.query(Integer.class).single()).isEqualTo(1);
		assertThat(service.forResident(tenant, flat).agreement().ownerPart().toString()).contains("Owner").doesNotContain("agreements/");
		refused("MAIN_TENANT_ONLY", () -> service.forResident(family, flat));

		refused("VALIDATION_FAILED", () -> service.submit(tenant, id, new AgreementForm.TenantPart(person("Tenant", null), witness("W2"))));
		service.submit(tenant, id, tenantPart());
		assertThat(status(id)).isEqualTo("SUBMITTED");
		assertThat(service.waiting()).isPositive();
		refused("LOCKED", () -> service.update(owner, id, terms(16000), null));
		refused("ALREADY_SUBMITTED", () -> service.submit(tenant, id, tenantPart()));

		var detail = service.detail(id);
		assertThat(detail.areaSqft()).isEqualByComparingTo("850.50");
		assertThat(service.list("SUBMITTED")).anySatisfy(r -> assertThat(r.id()).isEqualTo(id));
		service.fileUrl(id, key("index.pdf"));
		refused("NOT_FOUND", () -> service.fileUrl(id, key("other.pdf")));

		// the owner must fix it: the tenant's part stays, and it goes straight back to the operator
		service.reject(operatorUser(), id, "Wrong rent", "OWNER");
		refused("ALREADY_SUBMITTED", () -> service.submit(tenant, id, tenantPart()));
		service.update(owner, id, terms(16000), null);
		var fixed = service.detail(id).agreement();
		assertThat(fixed.status()).isEqualTo("SUBMITTED");
		assertThat(fixed.rejectReason()).isNull();
		assertThat(fixed.ownerPart().path("terms").path("rent").asInt()).isEqualTo(16000);
		assertThat(fixed.tenantPart().path("tenant").path("name").asString()).isEqualTo("Tenant");

		service.inProcess(operator, id);
		service.reject(operator, id, "Blurry PAN", "TENANT");
		service.submit(tenant, id, tenantPart());
		refused("VALIDATION_FAILED", () -> service.register(operator, id, "agreements/" + UUID.randomUUID() + "/x.pdf"));
		service.register(operator, id, key("registered.pdf"));
		assertThat(status(id)).isEqualTo("REGISTERED");
		assertThat(db.sql("select file_key from occupant_documents where occupant_id = ? and doc_type = 'AGREEMENT' and status = 'APPROVED'")
			.param(occupant).query(String.class).single()).isEqualTo(key("registered.pdf"));

		// the tenant opens their own uploads and the result, never the owner's documents
		residents.fileUrl(tenant, key("registered.pdf"));
		residents.fileUrl(tenant, key("Tenant-pan.pdf"));
		refused("NOT_FOUND", () -> residents.fileUrl(tenant, key("Owner-pan.pdf")));
		refused("NOT_FOUND", () -> residents.fileUrl(tenant, key("index.pdf")));
		refused("NOT_FOUND", () -> residents.fileUrl(family, key("Tenant-pan.pdf")));

		service.create(owner, flat, terms(17000), null); // renewal: the registered one is history
	}

	private UUID operatorUser() {
		db.sql("insert into auth.users (id, email) values (?, 'operator-test@example.test')").param(operator).update();
		db.sql("insert into users (id, role, name, auth_method) values (?, 'SUPER_ADMIN', 'Operator', 'EMAIL')").param(operator).update();
		return operator;
	}

}
