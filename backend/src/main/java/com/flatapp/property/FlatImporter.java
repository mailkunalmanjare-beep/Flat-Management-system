package com.flatapp.property;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validator;

import org.apache.poi.ss.usermodel.DataFormatter;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.ss.usermodel.Workbook;
import org.apache.poi.ss.usermodel.WorkbookFactory;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;

/**
 * P1-PROP-07: flats from an Excel sheet. Each row is saved through {@link PropertyService#createFlat}
 * in its own transaction, so a bad row is skipped and reported while the good rows stay.
 * ponytail: runs inside the request (500 rows ≈ a few seconds); move to the `jobs` queue if imports grow past ~5k rows.
 */
@Service
class FlatImporter {

	static final List<String> COLUMNS = List.of("Block", "Flat number", "Floor", "Type", "Area (sq ft)");

	static final int MAX_ROWS = 1000;

	record RowError(int row, String number, String message) {
	}

	record Result(int created, List<RowError> errors) {
	}

	private final PropertyService service;

	private final Validator validator;

	FlatImporter(PropertyService service, Validator validator) {
		this.service = service;
		this.validator = validator;
	}

	Result run(Tenant t, UUID propertyId, InputStream in) {
		service.requireProperty(t, propertyId);
		Sheet sheet;
		try (Workbook wb = WorkbookFactory.create(in)) {
			sheet = wb.getSheetAt(0);
		}
		catch (IOException | RuntimeException e) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILE", "Upload the .xlsx template filled in", "file");
		}
		if (sheet.getLastRowNum() > MAX_ROWS) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "TOO_MANY_ROWS", "Import at most " + MAX_ROWS + " flats at a time", "file");
		}
		DataFormatter fmt = new DataFormatter();
		Map<String, UUID> blockIds = new HashMap<>();
		List<RowError> errors = new ArrayList<>();
		int created = 0;
		for (int i = 1; i <= sheet.getLastRowNum(); i++) {
			Row r = sheet.getRow(i);
			String[] c = new String[COLUMNS.size()];
			for (int k = 0; k < c.length; k++) {
				c[k] = r == null ? "" : fmt.formatCellValue(r.getCell(k)).trim();
			}
			if (String.join("", c).isEmpty()) {
				continue;
			}
			String number = c[1];
			try {
				UUID blockId = c[0].isEmpty() ? null
						: blockIds.computeIfAbsent(c[0], name -> service.blockIdFor(t, propertyId, name));
				var req = new PropertyController.FlatRequest(propertyId, blockId, number, number(c[2], "Floor", Integer::valueOf),
						c[3].toUpperCase(), number(c[4], "Area", BigDecimal::new), null);
				for (ConstraintViolation<?> v : validator.validate(req)) {
					throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", label(v) + ": " + v.getMessage());
				}
				service.createFlat(t, req);
				created++;
			}
			catch (ApiException e) {
				errors.add(new RowError(i + 1, number, e.getMessage()));
			}
		}
		return new Result(created, errors);
	}

	static byte[] template() {
		try (var wb = new XSSFWorkbook(); var out = new ByteArrayOutputStream()) {
			Sheet s = wb.createSheet("Flats");
			Row head = s.createRow(0);
			for (int k = 0; k < COLUMNS.size(); k++) {
				head.createCell(k).setCellValue(COLUMNS.get(k));
				s.setColumnWidth(k, 16 * 256);
			}
			Row ex = s.createRow(1);
			ex.createCell(0).setCellValue("A");
			ex.createCell(1).setCellValue("A-101");
			ex.createCell(2).setCellValue(1);
			ex.createCell(3).setCellValue("2BHK");
			ex.createCell(4).setCellValue(950);
			wb.write(out);
			return out.toByteArray();
		}
		catch (IOException e) {
			throw new IllegalStateException(e);
		}
	}

	private static <T> T number(String s, String what, java.util.function.Function<String, T> parse) {
		if (s.isEmpty()) {
			return null;
		}
		try {
			return parse.apply(s.replace(",", ""));
		}
		catch (NumberFormatException e) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", what + " must be a number");
		}
	}

	private static String label(ConstraintViolation<?> v) {
		return switch (v.getPropertyPath().toString()) {
			case "number" -> "Flat number";
			case "type" -> "Type (use 1RK, 1BHK, 2BHK, 3BHK, 4BHK, SHOP, OFFICE or OTHER)";
			case "areaSqft" -> "Area";
			default -> "Floor";
		};
	}

}
