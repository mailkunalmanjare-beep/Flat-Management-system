package com.flatapp.platform;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;

import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.flatapp.common.ApiException;
import com.flatapp.file.FileService;

/** P1-SET-05: brand name falls back to the org name; a logo must be this org's. */
class BrandingTests {

	static final UUID ORG = UUID.fromString("00000000-0000-0000-0000-00000000000a");

	final OrganizationRepository orgs = mock(OrganizationRepository.class);
	final OrgSettingsRepository settings = mock(OrgSettingsRepository.class);
	final OrganizationService service = new OrganizationService(orgs, settings, mock(PlanRepository.class), mock(FileService.class));
	final OrgSettings s = new OrgSettings(ORG, InvoiceDetails.DEFAULTS);

	{
		given(orgs.findById(ORG)).willReturn(Optional.of(new Organization("Sunrise Rentals")));
		given(settings.findById(ORG)).willReturn(Optional.of(s));
	}

	@Test
	void blankBrandIsTheOrganizationName() {
		service.updateOrganization(ORG, "Sunrise Rentals", "  ", null);
		assertThat(service.brand(ORG)).isEqualTo(new OrganizationService.Brand("Sunrise Rentals", null));
	}

	@Test
	void brandNameAndLogoAreKept() {
		String key = "logos/" + ORG + "/a.png";
		service.updateOrganization(ORG, "Sunrise Rentals", " Rutej Homes ", key);
		assertThat(service.brand(ORG)).isEqualTo(new OrganizationService.Brand("Rutej Homes", key));
	}

	@Test
	void logoOfAnotherOrgOrKindIsRefused() {
		for (String key : new String[] { "logos/" + UUID.randomUUID() + "/a.png", "documents/" + ORG + "/a.png" }) {
			assertThatThrownBy(() -> service.updateOrganization(ORG, "Sunrise Rentals", null, key))
				.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("INVALID_FILE_KEY"));
		}
	}

}
