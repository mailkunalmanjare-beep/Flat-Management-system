package com.flatapp.property;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.UUID;

import jakarta.validation.Validation;

import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;

class FlatImporterTests {

	PropertyService service = mock(PropertyService.class);

	FlatImporter importer = new FlatImporter(service, Validation.buildDefaultValidatorFactory().getValidator());

	Tenant t = new Tenant(UUID.randomUUID(), UUID.randomUUID(), "OWNER_ADMIN");

	UUID property = UUID.randomUUID();

	@Test
	void goodRowsAreSavedAndBadRowsAreReportedWithTheirRowNumber() throws Exception {
		UUID blockA = UUID.randomUUID();
		when(service.blockIdFor(t, property, "A")).thenReturn(blockA);
		when(service.createFlat(eq(t), argThat(r -> r != null && "A-102".equals(r.number()))))
			.thenThrow(new ApiException(HttpStatus.CONFLICT, "FLAT_NUMBER_TAKEN", "Flat A-102 already exists here"));

		var result = importer.run(t, property, sheet(
				new Object[] { "A", "A-101", 1, "2bhk", 950 },
				new Object[] { "A", "A-102", 1, "2BHK", 950 },
				new Object[] {},
				new Object[] { "", "G-1", "ground", "SHOP", "" },
				new Object[] { "", "G-2", 0, "VILLA", "" },
				new Object[] { "A", "A-103", 1, "1BHK", "" }));

		assertThat(result.created()).isEqualTo(2);
		assertThat(result.errors()).extracting(FlatImporter.RowError::row).containsExactly(3, 5, 6);
		assertThat(result.errors().get(1).message()).isEqualTo("Floor must be a number");
		assertThat(result.errors().get(2).message()).startsWith("Type");
		verify(service, times(1)).blockIdFor(t, property, "A"); // looked up once, then cached
		verify(service).createFlat(eq(t), argThat(r -> "A-101".equals(r.number()) && "2BHK".equals(r.type()) && blockA.equals(r.blockId())));
	}

	@Test
	void aFileThatIsNotExcelIsRejected() {
		assertThatThrownBy(() -> importer.run(t, property, new ByteArrayInputStream("a,b".getBytes())))
			.isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("INVALID_FILE"));
	}

	@Test
	void theTemplateReadsBackAsOneValidRow() throws Exception {
		var result = importer.run(t, property, new ByteArrayInputStream(FlatImporter.template()));
		assertThat(result.errors()).isEmpty();
		verify(service).createFlat(eq(t), any());
	}

	static ByteArrayInputStream sheet(Object[]... rows) throws Exception {
		try (var wb = new XSSFWorkbook(); var out = new ByteArrayOutputStream()) {
			var s = wb.createSheet();
			var head = s.createRow(0);
			for (int k = 0; k < FlatImporter.COLUMNS.size(); k++) {
				head.createCell(k).setCellValue(FlatImporter.COLUMNS.get(k));
			}
			for (int i = 0; i < rows.length; i++) {
				var r = s.createRow(i + 1);
				for (int k = 0; k < rows[i].length; k++) {
					if (rows[i][k] instanceof Number n) {
						r.createCell(k).setCellValue(n.doubleValue());
					}
					else {
						r.createCell(k).setCellValue((String) rows[i][k]);
					}
				}
			}
			wb.write(out);
			return new ByteArrayInputStream(out.toByteArray());
		}
	}

}
