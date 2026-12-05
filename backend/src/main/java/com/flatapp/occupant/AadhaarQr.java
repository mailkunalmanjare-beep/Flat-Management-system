package com.flatapp.occupant;

import java.awt.Image;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import java.util.zip.GZIPInputStream;

import javax.imageio.ImageIO;

import org.springframework.http.HttpStatus;

import com.flatapp.common.ApiException;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.DecodeHintType;
import com.google.zxing.RGBLuminanceSource;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.qrcode.QRCodeReader;

/**
 * Reads the QR code printed on Aadhaar cards and e-Aadhaar (ADR-027), on our own server.
 * Secure QR (2019+): a decimal number → bytes → gzip → fields separated by byte 255; the reference id starts with
 * the last 4 digits of the Aadhaar number. Old cards: an XML element with attributes. Only the last 4 digits are
 * returned, never the full number. The photo and signature inside the Secure QR are ignored.
 */
public final class AadhaarQr {

	public record Details(String name, LocalDate dateOfBirth, String gender, String address, String last4) {
	}

	private AadhaarQr() {
	}

	/** Image (JPG/PNG) → details. 422 AADHAAR_QR_NOT_FOUND when no Aadhaar QR can be read. */
	public static Details read(byte[] image) {
		BufferedImage img;
		try {
			img = ImageIO.read(new ByteArrayInputStream(image));
		}
		catch (IOException e) {
			img = null;
		}
		if (img == null) {
			throw notFound();
		}
		// phone photos are large and the Secure QR is dense: try the original, then smaller copies
		for (int width : new int[] { img.getWidth(), 2000, 1400, 1000 }) {
			if (width > img.getWidth()) {
				continue;
			}
			String text = decode(width == img.getWidth() ? img : scale(img, width));
			if (text != null) {
				return parse(text);
			}
		}
		throw notFound();
	}

	static Details parse(String text) {
		String t = text.trim();
		if (t.startsWith("<")) {
			return parseXml(t);
		}
		if (t.matches("\\d{100,}")) {
			return parseSecure(t);
		}
		throw notFound();
	}

	private static Details parseSecure(String number) {
		byte[] raw = new BigInteger(number).toByteArray();
		byte[] data;
		try (var in = new GZIPInputStream(new ByteArrayInputStream(raw))) {
			data = in.readAllBytes();
		}
		catch (IOException e) {
			throw notFound();
		}
		// text fields come first; stop at the 17th separator (the photo bytes follow)
		List<String> f = new ArrayList<>();
		int start = 0;
		for (int i = 0; i < data.length && f.size() < 17; i++) {
			if ((data[i] & 0xFF) == 255) {
				f.add(new String(data, start, i - start, StandardCharsets.ISO_8859_1));
				start = i + 1;
			}
		}
		int o = !f.isEmpty() && f.get(0).startsWith("V") ? 1 : 0; // "V2"/"V3" prefix on newer codes
		if (f.size() < 16 + o) {
			throw notFound();
		}
		String ref = f.get(1 + o);
		// address order on the card: care of, house, street, landmark, location, VTC, PO, sub-district, district, state - PIN
		String address = join(f.get(5 + o), f.get(8 + o), f.get(13 + o), f.get(7 + o), f.get(9 + o), f.size() > 15 + o ? f.get(15 + o) : "",
				f.get(11 + o), f.get(14 + o), f.get(6 + o), f.get(12 + o)) + pin(f.get(10 + o));
		return new Details(utf8(f.get(2 + o)), date(f.get(3 + o)), gender(f.get(4 + o)), utf8(address),
				ref.length() >= 4 && ref.substring(0, 4).matches("\\d{4}") ? ref.substring(0, 4) : null);
	}

	private static Details parseXml(String xml) {
		Map<String, String> a = new java.util.HashMap<>();
		Matcher m = Pattern.compile("(\\w+)=\"([^\"]*)\"").matcher(xml);
		while (m.find()) {
			a.put(m.group(1), m.group(2).trim());
		}
		if (!a.containsKey("name")) {
			throw notFound();
		}
		String uid = a.getOrDefault("uid", "");
		LocalDate dob = date(a.get("dob"));
		if (dob == null && a.getOrDefault("yob", "").matches("\\d{4}")) {
			dob = LocalDate.of(Integer.parseInt(a.get("yob")), 1, 1);
		}
		String address = join(a.get("co"), a.get("house"), a.get("street"), a.get("lm"), a.get("loc"), a.get("vtc"), a.get("po"),
				a.get("subdist"), a.get("dist"), a.get("state")) + pin(a.get("pc"));
		return new Details(a.get("name"), dob, gender(a.get("gender")), address,
				uid.length() >= 4 && uid.matches("\\d+") ? uid.substring(uid.length() - 4) : null);
	}

	private static String decode(BufferedImage img) {
		int w = img.getWidth(), h = img.getHeight();
		int[] px = img.getRGB(0, 0, w, h, null, 0, w);
		var bitmap = new BinaryBitmap(new HybridBinarizer(new RGBLuminanceSource(w, h, px)));
		try {
			return new QRCodeReader().decode(bitmap, Map.of(DecodeHintType.TRY_HARDER, true,
					DecodeHintType.POSSIBLE_FORMATS, List.of(BarcodeFormat.QR_CODE))).getText();
		}
		catch (Exception e) { // NotFound / Checksum / Format: try the next size
			return null;
		}
	}

	private static BufferedImage scale(BufferedImage img, int width) {
		int height = img.getHeight() * width / img.getWidth();
		var out = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
		out.getGraphics().drawImage(img.getScaledInstance(width, height, Image.SCALE_SMOOTH), 0, 0, null);
		return out;
	}

	private static String join(String... parts) {
		return Stream.of(parts).filter(Objects::nonNull).map(String::trim).filter(s -> !s.isEmpty()).distinct()
			.collect(Collectors.joining(", "));
	}

	private static String pin(String pc) {
		return pc == null || pc.isBlank() ? "" : " - " + pc.trim();
	}

	private static LocalDate date(String s) {
		if (s == null) {
			return null;
		}
		for (String p : Arrays.asList("dd-MM-yyyy", "dd/MM/yyyy", "yyyy-MM-dd")) {
			try {
				return LocalDate.parse(s.trim(), DateTimeFormatter.ofPattern(p));
			}
			catch (Exception e) {
				// next pattern
			}
		}
		return null;
	}

	private static String gender(String g) {
		if (g == null || g.isBlank()) {
			return null;
		}
		return switch (Character.toUpperCase(g.trim().charAt(0))) {
			case 'M' -> "M";
			case 'F' -> "F";
			case 'T' -> "T";
			default -> null;
		};
	}

	/** Secure QR text is UTF-8 bytes; they were split as ISO-8859-1 so byte 255 stays a separator. */
	private static String utf8(String latin1) {
		return new String(latin1.getBytes(StandardCharsets.ISO_8859_1), StandardCharsets.UTF_8);
	}

	private static ApiException notFound() {
		return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "AADHAAR_QR_NOT_FOUND",
				"Could not read the QR code on this Aadhaar. Upload a clear photo of the side with the QR code, or type the details.");
	}

}
