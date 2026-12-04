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

}
