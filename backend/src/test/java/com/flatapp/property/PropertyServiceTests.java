package com.flatapp.property;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.platform.OrganizationService;

class PropertyServiceTests {

	static final UUID ORG = UUID.randomUUID();
	static final UUID PROPERTY = UUID.randomUUID();
	final Tenant owner = new Tenant(ORG, UUID.randomUUID(), "OWNER_ADMIN");

	final PropertyRepository properties = mock(PropertyRepository.class);
	final BlockRepository blocks = mock(BlockRepository.class);
	final FlatRepository flats = mock(FlatRepository.class);
	final OrganizationService orgs = mock(OrganizationService.class);
	final PropertyService service = new PropertyService(properties, blocks, flats, orgs);

	final Property tower = new Property(ORG, owner.userId(), new PropertyController.PropertyRequest("Tower", null, null, null, null));

	static PropertyController.FlatRequest flat(String number, String status) {
		return new PropertyController.FlatRequest(PROPERTY, null, number, 1, "2BHK", null, status);
	}

	static String code(Throwable e) {
		return ((ApiException) e).code();
	}

	@Test
	void otherOrgsPropertyIsNotFound() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.empty());

		assertThatThrownBy(() -> service.createFlat(owner, flat("101", null)))
			.satisfies(e -> assertThat(code(e)).isEqualTo("NOT_FOUND"));
	}

	@Test
	void planFlatLimitBlocksNewFlat() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.of(25));
		given(flats.countLiveInOrg(ORG)).willReturn(25L);

		assertThatThrownBy(() -> service.createFlat(owner, flat("101", null)))
			.satisfies(e -> assertThat(code(e)).isEqualTo("PLAN_FLAT_LIMIT"));
		verify(flats, never()).saveAndFlush(any());
	}

	@Test
	void duplicateFlatNumberIsRejected() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.empty());
		given(flats.numberTaken(any(), any(), any(), any())).willReturn(true);

		assertThatThrownBy(() -> service.createFlat(owner, flat("101", null)))
			.satisfies(e -> assertThat(((ApiException) e).field()).isEqualTo("number"));
	}

	@Test
	void flatNumberIsStoredUppercase() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.empty());
		given(flats.saveAndFlush(any())).willAnswer(i -> i.getArgument(0));

		service.createFlat(owner, flat(" a-101 ", null));

		verify(flats).saveAndFlush(org.mockito.ArgumentMatchers.argThat(f -> f.number.equals("A-101") && f.status.equals("VACANT")));
	}

	@Test
	void occupiedIsOnlySetByALease() {
		Flat f = new Flat(ORG, PROPERTY, owner.userId());
		given(flats.findLive(f.id, ORG)).willReturn(Optional.of(f));

		assertThatThrownBy(() -> service.updateFlat(owner, f.id, flat("101", "OCCUPIED")))
			.satisfies(e -> assertThat(code(e)).isEqualTo("STATUS_SET_BY_LEASE"));
	}

	@Test
	void propertyWithFlatsCannotBeArchived() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(flats.countLive(ORG, PROPERTY)).willReturn(3L);

		assertThatThrownBy(() -> service.archiveProperty(owner, PROPERTY))
			.satisfies(e -> assertThat(code(e)).isEqualTo("PROPERTY_HAS_FLATS"));
		assertThat(tower.deletedAt).isNull();
	}

	// --- P1-PROP-09: many flats at once ---

	static PropertyController.FlatsRequest bulk(UUID blockId, String newBlock, String... numbers) {
		return new PropertyController.FlatsRequest(blockId, newBlock,
				java.util.Arrays.stream(numbers).map(n -> new PropertyController.NewFlat(n, 1, "1BHK")).toList());
	}

	void bulkFails(PropertyController.FlatsRequest req, String expected) {
		assertThatThrownBy(() -> service.createFlats(owner, PROPERTY, req))
			.satisfies(e -> assertThat(code(e)).isEqualTo(expected));
		verify(flats, never()).saveAllAndFlush(any());
	}

	@Test
	void bulkSavesEveryFlatInTheBlock() {
		UUID wing = UUID.randomUUID();
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.of(25));
		given(flats.countLiveInOrg(ORG)).willReturn(23L);
		given(blocks.findLiveId(PROPERTY, "B")).willReturn(Optional.of(wing));
		var saved = new java.util.ArrayList<Flat>();
		given(flats.saveAllAndFlush(any())).willAnswer(i -> {
			i.<Iterable<Flat>>getArgument(0).forEach(saved::add);
			return saved;
		});

		assertThat(service.createFlats(owner, PROPERTY, bulk(null, "B", "101", "102"))).isEqualTo(2);

		assertThat(saved).extracting(f -> f.number).containsExactly("101", "102");
		assertThat(saved).allMatch(f -> wing.equals(f.blockId) && ORG.equals(f.orgId) && f.version == null);
	}

	@Test
	void bulkOverThePlanLimitSavesNothing() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.of(25));
		given(flats.countLiveInOrg(ORG)).willReturn(24L);

		bulkFails(bulk(null, null, "101", "102"), "PLAN_FLAT_LIMIT");
	}

	@Test
	void bulkWithANumberTwiceOrAlreadyUsedSavesNothing() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		given(orgs.maxFlats(ORG)).willReturn(Optional.empty());
		bulkFails(bulk(null, null, "a1", "A1"), "FLAT_NUMBER_TAKEN");

		given(flats.takenNumbers(any(), any(), any())).willReturn(java.util.List.of("101"));
		bulkFails(bulk(null, null, "101", "102"), "FLAT_NUMBER_TAKEN");
	}

	@Test
	void bulkNeedsTheOrgsPropertyAndItsBlock() {
		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.empty());
		bulkFails(bulk(null, null, "101"), "NOT_FOUND");

		given(properties.findLive(PROPERTY, ORG)).willReturn(Optional.of(tower));
		bulkFails(bulk(UUID.randomUUID(), null, "101"), "BLOCK_NOT_IN_PROPERTY");
		bulkFails(bulk(UUID.randomUUID(), "B", "101"), "BLOCK_AMBIGUOUS");
	}

	// --- P1-PROP-03: rename and delete a block ---

	@Test
	void blockIsRenamedUnlessTheNameIsTaken() {
		Block wing = new Block(ORG, PROPERTY, "Wing A");
		given(blocks.findLive(wing.id, ORG)).willReturn(Optional.of(wing));
		given(blocks.saveAndFlush(any())).willAnswer(i -> i.getArgument(0));

		service.renameBlock(owner, wing.id, "  Wing B ");
		assertThat(wing.name).isEqualTo("Wing B");

		given(blocks.existsLiveOther(PROPERTY, "Wing C", wing.id)).willReturn(true);
		assertThatThrownBy(() -> service.renameBlock(owner, wing.id, "Wing C"))
			.satisfies(e -> assertThat(code(e)).isEqualTo("BLOCK_NAME_TAKEN"));
		assertThat(wing.name).isEqualTo("Wing B");
	}

	@Test
	void otherOrgsBlockIsNotFound() {
		UUID id = UUID.randomUUID();
		given(blocks.findLive(id, ORG)).willReturn(Optional.empty());

		assertThatThrownBy(() -> service.renameBlock(owner, id, "X")).satisfies(e -> assertThat(code(e)).isEqualTo("NOT_FOUND"));
		assertThatThrownBy(() -> service.deleteBlock(owner, id)).satisfies(e -> assertThat(code(e)).isEqualTo("NOT_FOUND"));
	}

	Flat flatIn(Block b, String number, String status) {
		Flat f = new Flat(ORG, PROPERTY, owner.userId());
		f.blockId = b.id;
		f.number = number;
		f.status = status;
		return f;
	}

	@Test
	void deletingABlockDeletesItsFlats() {
		Block wing = new Block(ORG, PROPERTY, "Wing A");
		Flat a = flatIn(wing, "101", "VACANT"), b = flatIn(wing, "102", "MAINTENANCE");
		given(blocks.findLive(wing.id, ORG)).willReturn(Optional.of(wing));
		given(flats.findLiveInBlock(ORG, wing.id)).willReturn(java.util.List.of(a, b));

		assertThat(service.deleteBlock(owner, wing.id)).isEqualTo(2);
		assertThat(java.util.List.of(wing.deletedAt, a.deletedAt, b.deletedAt)).doesNotContainNull();
	}

	@Test
	void aBlockWithTenantsIsNotDeleted() {
		Block wing = new Block(ORG, PROPERTY, "Wing A");
		Flat vacant = flatIn(wing, "101", "VACANT");
		given(blocks.findLive(wing.id, ORG)).willReturn(Optional.of(wing));
		given(flats.findLiveInBlock(ORG, wing.id))
			.willReturn(java.util.List.of(vacant, flatIn(wing, "202", "OCCUPIED"), flatIn(wing, "102", "OCCUPIED")));

		assertThatThrownBy(() -> service.deleteBlock(owner, wing.id))
			.satisfies(e -> assertThat(code(e)).isEqualTo("BLOCK_HAS_TENANTS"))
			.hasMessageContaining("102, 202");
		assertThat(wing.deletedAt).isNull();
		assertThat(vacant.deletedAt).isNull();
	}

}
