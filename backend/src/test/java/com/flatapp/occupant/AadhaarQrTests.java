package com.flatapp.occupant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.zip.GZIPOutputStream;

import org.junit.jupiter.api.Test;

import com.flatapp.common.ApiException;

class AadhaarQrTests {

	@Test
	void readsSecureQr() throws Exception {
		// V2 layout: version, indicator, reference id, name, dob, gender, care of, district, landmark, house,
		// location, pincode, post office, state, street, sub-district, VTC, then photo bytes
		String[] f = { "V2", "3", "123420190101120000000", "Priya Shah", "02-03-1994", "F", "D/O Ramesh Shah", "Nashik", "Near Temple",
				"12", "MG Road", "422001", "Nashik HO", "Maharashtra", "Lane 4", "Nashik", "Nashik City" };
		var bytes = new ByteArrayOutputStream();
		for (String s : f) {
			bytes.write(s.getBytes(StandardCharsets.UTF_8));
			bytes.write(255);
		}
		bytes.write(new byte[] { 1, 2, 3 }); // photo
		var gz = new ByteArrayOutputStream();
		try (var out = new GZIPOutputStream(gz)) {
			out.write(bytes.toByteArray());
		}
		String number = new BigInteger(1, gz.toByteArray()).toString();
		var d = AadhaarQr.parse(number);
		// the same code as a photo-sized PNG goes through the image path
		assertThat(AadhaarQr.read(png(number)).name()).isEqualTo("Priya Shah");

		assertThat(d.name()).isEqualTo("Priya Shah");
		assertThat(d.dateOfBirth()).isEqualTo(LocalDate.of(1994, 3, 2));
		assertThat(d.gender()).isEqualTo("F");
		assertThat(d.last4()).isEqualTo("1234");
		assertThat(d.address()).startsWith("D/O Ramesh Shah, 12, Lane 4, Near Temple, MG Road, Nashik City, Nashik HO, Nashik")
			.endsWith("Maharashtra - 422001");
	}

	private static byte[] png(String text) throws Exception {
		var m = new com.google.zxing.qrcode.QRCodeWriter().encode(text, com.google.zxing.BarcodeFormat.QR_CODE, 1600, 1600);
		var img = new java.awt.image.BufferedImage(m.getWidth(), m.getHeight(), java.awt.image.BufferedImage.TYPE_INT_RGB);
		for (int x = 0; x < m.getWidth(); x++) {
			for (int y = 0; y < m.getHeight(); y++) {
				img.setRGB(x, y, m.get(x, y) ? 0 : 0xFFFFFF);
			}
		}
		var out = new ByteArrayOutputStream();
		javax.imageio.ImageIO.write(img, "png", out);
		return out.toByteArray();
	}

	@Test
	void readsOldXmlQrAndKeepsOnlyLast4() {
		var d = AadhaarQr.parse("<?xml version=\"1.0\"?><PrintLetterBarcodeData uid=\"123456789012\" name=\"Amit Kumar\" gender=\"M\" "
				+ "yob=\"1990\" co=\"S/O Raj\" house=\"5\" loc=\"Kothrud\" vtc=\"Pune\" dist=\"Pune\" state=\"Maharashtra\" pc=\"411038\"/>");
		assertThat(d.last4()).isEqualTo("9012");
		assertThat(d.dateOfBirth()).isEqualTo(LocalDate.of(1990, 1, 1));
		assertThat(d.address()).isEqualTo("S/O Raj, 5, Kothrud, Pune, Maharashtra - 411038");
	}

	@Test
	void anyOtherQrIsRefused() {
		assertThatThrownBy(() -> AadhaarQr.parse("https://example.com")).isInstanceOf(ApiException.class);
		assertThatThrownBy(() -> AadhaarQr.read(new byte[] { 1, 2, 3 })).isInstanceOf(ApiException.class);
	}

}
