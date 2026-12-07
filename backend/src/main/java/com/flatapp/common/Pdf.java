package com.flatapp.common;

import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.util.List;
import java.util.function.Consumer;

import org.openpdf.text.Document;
import org.openpdf.text.Element;
import org.openpdf.text.Font;
import org.openpdf.text.Image;
import org.openpdf.text.PageSize;
import org.openpdf.text.Paragraph;
import org.openpdf.text.Phrase;
import org.openpdf.text.Rectangle;
import org.openpdf.text.pdf.PdfPCell;
import org.openpdf.text.pdf.PdfPTable;
import org.openpdf.text.pdf.PdfWriter;

/**
 * Small builder for the app's PDFs (invoice, receipt, settlement, reports) with OpenPDF (ADR-023).
 * Built on request, not stored: a PDF is a view of rows that never change after issue.
 * ponytail: built-in Helvetica has no ₹ glyph, so amounts print as "Rs."; bundle a TTF when Hindi PDFs are needed.
 */
public final class Pdf {

	private static final Color BLUE = new Color(0x3D, 0x7B, 0xF7);
	private static final Color MUTED = new Color(0x8A, 0x94, 0xA6);
	private static final Color HEAD_BG = new Color(0xF6, 0xF8, 0xFD);

	static final Font TITLE = new Font(Font.HELVETICA, 18, Font.BOLD, BLUE);
	static final Font H2 = new Font(Font.HELVETICA, 12, Font.BOLD);
	static final Font BODY = new Font(Font.HELVETICA, 10);
	static final Font BOLD = new Font(Font.HELVETICA, 10, Font.BOLD);
	static final Font SMALL = new Font(Font.HELVETICA, 8, Font.NORMAL, MUTED);

	private final Document doc;

	private Pdf(Document doc) {
		this.doc = doc;
	}

	public static byte[] build(Consumer<Pdf> content) {
		var out = new ByteArrayOutputStream();
		var doc = new Document(PageSize.A4, 40, 40, 40, 40);
		PdfWriter.getInstance(doc, out);
		doc.open();
		content.accept(new Pdf(doc));
		doc.close();
		return out.toByteArray();
	}

	/** Money for PDFs: Rs. 1,25,000.00. */
	public static String rs(java.math.BigDecimal v) {
		return Money.inr(v).replace("₹", "Rs. ");
	}

	public Pdf title(String text) {
		add(new Paragraph(text, TITLE));
		return this;
	}

	/** P1-SET-05: the organization's logo (PNG/JPG, 40 pt high) left of its name; a missing or broken logo prints the name only. */
	public Pdf title(String text, byte[] logo) {
		if (logo != null) {
			try {
				Image img = Image.getInstance(logo);
				img.scaleToFit(160, 40);
				PdfPTable t = new PdfPTable(new float[] { 1, 5 });
				t.setWidthPercentage(100);
				PdfPCell l = new PdfPCell(img, false);
				l.setBorder(Rectangle.NO_BORDER);
				l.setVerticalAlignment(Element.ALIGN_MIDDLE);
				PdfPCell n = new PdfPCell(new Phrase(text, TITLE));
				n.setBorder(Rectangle.NO_BORDER);
				n.setVerticalAlignment(Element.ALIGN_MIDDLE);
				t.addCell(l);
				t.addCell(n);
				add(t);
				return this;
			}
			catch (Exception e) {
				// not an image we can read: fall through to the name only
			}
		}
		return title(text);
	}

	public Pdf heading(String text) {
		Paragraph p = new Paragraph(text, H2);
		p.setSpacingBefore(12);
		p.setSpacingAfter(4);
		add(p);
		return this;
	}

	public Pdf text(String text) {
		add(new Paragraph(text == null ? "" : text, BODY));
		return this;
	}

	public Pdf small(String text) {
		add(new Paragraph(text, SMALL));
		return this;
	}

	/** Label / value pairs in two columns. */
	public Pdf facts(List<String[]> pairs) {
		PdfPTable t = new PdfPTable(2);
		t.setWidthPercentage(100);
		t.setSpacingBefore(8);
		for (String[] p : pairs) {
			t.addCell(cell(p[0], SMALL, false, Element.ALIGN_LEFT));
			t.addCell(cell(p[1], BODY, false, Element.ALIGN_LEFT));
		}
		add(t);
		return this;
	}

	/**
	 * Table with a header row. Columns listed in {@code rightAligned} (money) are right-aligned.
	 * A row starting with "=" is printed bold (totals) without the marker.
	 */
	public Pdf table(List<String> head, List<List<String>> rows, float[] widths, int... rightAligned) {
		PdfPTable t = new PdfPTable(widths);
		t.setWidthPercentage(100);
		t.setSpacingBefore(8);
		for (int c = 0; c < head.size(); c++) {
			PdfPCell h = cell(head.get(c), BOLD, true, align(c, rightAligned));
			t.addCell(h);
		}
		for (List<String> r : rows) {
			boolean bold = !r.isEmpty() && r.get(0).startsWith("=");
			for (int c = 0; c < r.size(); c++) {
				String v = c == 0 && bold ? r.get(0).substring(1) : r.get(c);
				t.addCell(cell(v, bold ? BOLD : BODY, false, align(c, rightAligned)));
			}
		}
		add(t);
		return this;
	}

	private static int align(int c, int[] right) {
		for (int r : right) {
			if (r == c) {
				return Element.ALIGN_RIGHT;
			}
		}
		return Element.ALIGN_LEFT;
	}

	private static PdfPCell cell(String text, Font font, boolean head, int align) {
		PdfPCell c = new PdfPCell(new Phrase(text == null ? "" : text, font));
		c.setBorder(Rectangle.BOTTOM);
		c.setBorderColor(new Color(0xE3, 0xE8, 0xF2));
		c.setPadding(6);
		c.setHorizontalAlignment(align);
		if (head) {
			c.setBackgroundColor(HEAD_BG);
		}
		return c;
	}

	private void add(Element e) {
		doc.add(e);
	}

}
