package com.flatapp.common;

import static org.assertj.core.api.Assertions.assertThat;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;

import javax.imageio.ImageIO;

import org.junit.jupiter.api.Test;

/** P1-SET-05: a logo goes in the PDF header; a broken one never stops the PDF. */
class PdfTests {

	@Test
	void logoIsDrawnAndABrokenOneIsSkipped() throws Exception {
		var png = new ByteArrayOutputStream();
		ImageIO.write(new BufferedImage(64, 64, BufferedImage.TYPE_INT_RGB), "png", png);
		byte[] plain = Pdf.build(p -> p.title("Rutej Homes"));
		byte[] withLogo = Pdf.build(p -> p.title("Rutej Homes", png.toByteArray()));
		byte[] broken = Pdf.build(p -> p.title("Rutej Homes", new byte[] { 1, 2, 3 }));

		assertThat(new String(withLogo, 0, 5)).isEqualTo("%PDF-");
		assertThat(withLogo.length).isGreaterThan(plain.length + 50); // the image is embedded
		assertThat(new String(broken, 0, 5)).isEqualTo("%PDF-");
	}

}
