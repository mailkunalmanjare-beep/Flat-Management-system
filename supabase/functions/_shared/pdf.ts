// Port of common/Pdf.java: a small builder for invoices, receipts, settlements and reports (A4, 40 pt margins).
// ponytail: built-in Helvetica has no ₹ or Devanagari, so amounts print as "Rs." and other unknown letters as "?"; bundle a TTF when Hindi PDFs are needed.
import { PDFDocument, type PDFFont, type PDFImage, type PDFPage, type RGB, rgb, StandardFonts } from "npm:pdf-lib@1.17.1";

const W = 595.28, H = 841.89, M = 40, PAD = 6;
const BLUE = rgb(0x3d / 255, 0x7b / 255, 0xf7 / 255), MUTED = rgb(0x8a / 255, 0x94 / 255, 0xa6 / 255), BLACK = rgb(0, 0, 0);
const HEAD = rgb(0xf6 / 255, 0xf8 / 255, 0xfd / 255), LINE = rgb(0xe3 / 255, 0xe8 / 255, 0xf2 / 255);
type Style = { bold?: boolean; size: number; color?: RGB };
const BODY: Style = { size: 10 }, BOLD: Style = { size: 10, bold: true }, SMALL: Style = { size: 8, color: MUTED };
type Cell = { text: string; style: Style; right?: boolean };

export class Pdf {
  private page!: PDFPage;
  private y = 0;
  private known: Set<number>;
  constructor(private doc: PDFDocument, private regular: PDFFont, private bold: PDFFont, private img: PDFImage | null) {
    this.known = new Set(regular.getCharacterSet());
    this.newPage();
  }
  private newPage() {
    this.page = this.doc.addPage([W, H]);
    this.y = H - M;
  }
  private font = (s: Style) => s.bold ? this.bold : this.regular;
  private clean = (s: string) => [...s.replaceAll("₹", "Rs. ").replace(/\s/g, " ")].map((c) => this.known.has(c.codePointAt(0)!) ? c : "?").join("");
  private wrap(text: string, s: Style, width: number): string[] {
    const f = this.font(s), out: string[] = [];
    let cur = "";
    const fits = (t: string) => f.widthOfTextAtSize(t, s.size) <= width;
    for (let w of this.clean(text).split(" ")) {
      if (fits(cur ? cur + " " + w : w)) {
        cur = cur ? cur + " " + w : w;
        continue;
      }
      if (cur) out.push(cur);
      while (!fits(w) && w.length > 1) { // a word longer than the line
        let n = w.length - 1;
        while (n > 1 && !fits(w.slice(0, n))) n--;
        out.push(w.slice(0, n));
        w = w.slice(n);
      }
      cur = w;
    }
    return [...out, cur];
  }
  private put(text: string, s: Style, x: number, baseline: number) {
    if (text) this.page.drawText(text, { x, y: baseline, size: s.size, font: this.font(s), color: s.color ?? BLACK });
  }
  private para(text: string, s: Style, before = 0, after = 0) {
    this.y -= before;
    for (const l of this.wrap(text, s, W - 2 * M)) {
      if (this.y - s.size * 1.5 < M) this.newPage();
      this.put(l, s, M, this.y - s.size * 1.1);
      this.y -= s.size * 1.5;
    }
    this.y -= after;
    return this;
  }
  /** The organization's logo (40 pt high) left of its name; no or broken logo prints the name only. */
  title(text: string) {
    const s: Style = { size: 18, bold: true, color: BLUE };
    if (!this.img) return this.para(text, s);
    const k = Math.min(160 / this.img.width, 40 / this.img.height, 1), w = this.img.width * k, h = this.img.height * k;
    this.page.drawImage(this.img, { x: M, y: this.y - h, width: w, height: h });
    const lines = this.wrap(text, s, W - 2 * M - w - 12);
    lines.forEach((l, i) => this.put(l, s, M + w + 12, this.y - h / 2 - 6 - i * 24 + (lines.length - 1) * 12));
    this.y -= Math.max(h, lines.length * 24) + 8;
    return this;
  }
  heading = (text: string) => this.para(text, { size: 12, bold: true }, 12, 4);
  text = (text: string) => this.para(text, BODY);
  small = (text: string) => this.para(text, SMALL);
  /** Label / value pairs. */
  facts(pairs: [string, string][]) {
    this.y -= 8;
    for (const [k, v] of pairs) this.row([{ text: k, style: SMALL }, { text: v, style: BODY }], [1, 1]);
    return this;
  }
  /** A row starting with "=" is a total: bold, without the marker. */
  table(head: string[], rows: string[][], widths: number[], right: number[] = []) {
    this.y -= 8;
    const header = head.map((text, i) => ({ text, style: BOLD, right: right.includes(i) }));
    this.row(header, widths, HEAD);
    for (const r of rows) {
      const b = r[0]?.startsWith("=");
      this.row(r.map((v, i) => ({ text: b && i === 0 ? v.slice(1) : v, style: b ? BOLD : BODY, right: right.includes(i) })), widths, undefined, header);
    }
    return this;
  }
  /** Two per line, five lines a page, each with a cutting line: QR code at the left, flat and meter number at the right. */
  stickers(list: { title: string; top: string; code: string; size: number; dark: (r: number, c: number) => boolean }[]) {
    const w = (W - 2 * M) / 2, h = (H - 2 * M) / 5, qr = 108;
    list.forEach((s, n) => {
      if (n && n % 10 === 0) this.newPage();
      const x = M + (n % 2) * w, top = H - M - Math.floor(n % 10 / 2) * h, one = qr / s.size, tx = x + qr + 26, room = w - qr - 36;
      this.page.drawRectangle({ x, y: top - h, width: w, height: h, borderColor: MUTED, borderWidth: 0.7, borderDashArray: [4, 4] });
      for (let r = 0; r < s.size; r++) {
        for (let c = 0; c < s.size; c++) {
          if (s.dark(r, c)) this.page.drawRectangle({ x: x + 14 + c * one, y: top - 22 - (r + 1) * one, width: one + 0.15, height: one + 0.15, color: BLACK });
        }
      }
      const big: Style = { size: 26, bold: true };
      while (big.size > 9 && this.bold.widthOfTextAtSize(this.clean(s.title), big.size) > room) big.size--;
      this.put(this.wrap(s.top, SMALL, room)[0], SMALL, tx, top - 32);
      this.put(this.wrap(s.title, big, room)[0], big, tx, top - 62);
      this.put("METER", SMALL, tx, top - 86);
      this.put(s.code, { size: 22, bold: true }, tx, top - 108);
      this.put("Paste beside the meter. Keep this sticker and the meter number in one photo.", { size: 6, color: MUTED }, x + 14, top - h + 10);
    });
    return this;
  }
  private row(cells: Cell[], widths: number[], bg?: RGB, header?: Cell[]) {
    const unit = (W - 2 * M) / widths.reduce((a, b) => a + b, 0), cols = widths.map((w) => w * unit);
    const lines = cells.map((c, i) => this.wrap(c.text ?? "", c.style, cols[i] - 2 * PAD));
    const h = Math.max(...lines.map((l, i) => l.length * cells[i].style.size * 1.35)) + 2 * PAD;
    if (this.y - h < M) {
      this.newPage();
      if (header) this.row(header, widths, HEAD);
    }
    if (bg) this.page.drawRectangle({ x: M, y: this.y - h, width: W - 2 * M, height: h, color: bg });
    let x = M;
    cells.forEach((c, i) => {
      const s = c.style;
      lines[i].forEach((l, n) =>
        this.put(l, s, c.right ? x + cols[i] - PAD - this.font(s).widthOfTextAtSize(l, s.size) : x + PAD, this.y - PAD - s.size * (1 + n * 1.35)));
      x += cols[i];
    });
    this.y -= h;
    this.page.drawLine({ start: { x: M, y: this.y }, end: { x: W - M, y: this.y }, thickness: 0.5, color: LINE });
  }
}
export async function buildPdf(content: (p: Pdf) => void, logo: Uint8Array | null = null): Promise<Uint8Array> {
  const doc = await PDFDocument.create();
  let img: PDFImage | null = null;
  if (logo) img = await (logo[0] === 0x89 ? doc.embedPng(logo) : doc.embedJpg(logo)).catch(() => null);
  content(new Pdf(doc, await doc.embedFont(StandardFonts.Helvetica), await doc.embedFont(StandardFonts.HelveticaBold), img));
  return await doc.save();
}
