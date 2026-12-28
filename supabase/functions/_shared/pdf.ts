// Port of common/Pdf.java: a small builder for invoices, receipts, settlements and reports (A4, 40 pt margins).
// ponytail: built-in Helvetica has no ₹ or Devanagari, so amounts print as "Rs." and other unknown letters as "?"; bundle a TTF when Hindi PDFs are needed.
import qrcode from "npm:qrcode-generator@1.4.4";
import type { PDFDocument, PDFFont, PDFImage, PDFPage, RGB } from "npm:pdf-lib@1.17.1";

/** pdf-lib's own rgb(): the library takes most of the server's start-up time, so only buildPdf loads it. */
const rgb = (red: number, green: number, blue: number) => ({ type: "RGB", red, green, blue }) as RGB;

const W = 595.28, H = 841.89, M = 40, PAD = 6;
const BLUE = rgb(0x3d / 255, 0x7b / 255, 0xf7 / 255), MUTED = rgb(0x8a / 255, 0x94 / 255, 0xa6 / 255), BLACK = rgb(0, 0, 0);
const NAVY = rgb(0x16 / 255, 0x23 / 255, 0x3f / 255), WHITE = rgb(1, 1, 1), SKY = rgb(0xa6 / 255, 0xd2 / 255, 1), SOFT = rgb(0xee / 255, 0xf4 / 255, 1), ZEBRA = rgb(0xf8 / 255, 0xfa / 255, 0xfd / 255);
const LINE = rgb(0xe3 / 255, 0xe8 / 255, 0xf2 / 255);
type Style = { bold?: boolean; size: number; color?: RGB };
const BODY: Style = { size: 10 }, BOLD: Style = { size: 10, bold: true }, SMALL: Style = { size: 8, color: MUTED };
/** Colours of the amount box: [box, text]. */
const TONE = {
  due: [SOFT, rgb(0x14 / 255, 0x50 / 255, 0xb8 / 255)],
  late: [rgb(0xfd / 255, 0xec / 255, 0xec / 255), rgb(0xb4 / 255, 0x28 / 255, 0x28 / 255)],
  paid: [rgb(0xe3 / 255, 0xf5 / 255, 0xeb / 255), rgb(0x1e / 255, 0x7a / 255, 0x4c / 255)],
  off: [rgb(0xf0 / 255, 0xef / 255, 0xf3 / 255), rgb(0x4f / 255, 0x53 / 255, 0x60 / 255)],
} satisfies Record<string, [RGB, RGB]>;
export type Tone = keyof typeof TONE;
export type Qr = { size: number; dark: (r: number, c: number) => boolean };
export function qrOf(text: string): Qr {
  const q = qrcode(0, "M");
  q.addData(text);
  q.make();
  return { size: q.getModuleCount(), dark: (r, c) => q.isDark(r, c) };
}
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
  // --- the bill design (P1-BILL-09): invoices and receipts ---
  private round(x: number, top: number, w: number, h: number, r: number, color: RGB) {
    this.page.drawSvgPath(`M${r} 0H${w - r}Q${w} 0 ${w} ${r}V${h - r}Q${w} ${h} ${w - r} ${h}H${r}Q0 ${h} 0 ${h - r}V${r}Q0 0 ${r} 0Z`, { x, y: top, color });
  }
  private width = (text: string, s: Style) => this.font(s).widthOfTextAtSize(this.clean(text), s.size);
  /** One line, made smaller until it fits (at the end it is cut). */
  private fit(text: string, s: Style, x: number, baseline: number, room: number, right = false) {
    const z = { ...s };
    while (z.size > s.size * 0.6 && this.width(text, z) > room) z.size -= 0.5;
    const l = this.wrap(text, z, room)[0];
    this.put(l, z, right ? x + room - this.width(l, z) : x, baseline);
  }
  private room(h: number) {
    if (this.y - h < M) this.newPage();
  }
  private squares(q: Qr, x: number, top: number, side: number) {
    const one = side / q.size;
    for (let r = 0; r < q.size; r++) {
      for (let c = 0; c < q.size; c++) if (q.dark(r, c)) this.page.drawRectangle({ x: x + c * one, y: top - (r + 1) * one, width: one + 0.15, height: one + 0.15, color: BLACK });
    }
  }
  /** The dark band at the top of the first page: whose bill it is, and which. */
  letterhead(name: string, kind: string, no: string) {
    const h = 124, mid = H - h / 2;
    this.page.drawRectangle({ x: 0, y: H - h, width: W, height: h, color: NAVY });
    this.page.drawCircle({ x: W - 24, y: H - 6, size: 92, color: BLUE, opacity: 0.35 });
    this.page.drawCircle({ x: W - 118, y: H + 22, size: 62, color: SKY, opacity: 0.18 });
    this.page.drawRectangle({ x: 0, y: H - h - 4, width: W, height: 4, color: BLUE });
    this.round(M, mid + 28, 56, 56, 12, WHITE);
    if (this.img) {
      const k = Math.min(44 / this.img.width, 44 / this.img.height), w = this.img.width * k, ih = this.img.height * k;
      this.page.drawImage(this.img, { x: M + 28 - w / 2, y: mid - ih / 2, width: w, height: ih });
    } else {
      const s: Style = { size: 26, bold: true, color: BLUE }, first = this.clean([...name.trim()][0] ?? "").toUpperCase();
      this.put(first, s, M + 28 - this.width(first, s) / 2, mid - 9);
    }
    const x = M + 72, room = W - M - 180 - x, big: Style = { size: 19, bold: true, color: WHITE };
    while (big.size > 11 && this.wrap(name, big, room).length > 2) big.size--;
    const lines = this.wrap(name, big, room).slice(0, 2);
    lines.forEach((l, i) => this.put(l, big, x, mid - 6 + (lines.length - 1) * big.size * 0.63 - i * big.size * 1.26));
    this.fit(kind, { size: 24, bold: true, color: WHITE }, W - M - 170, mid + 2, 170, true);
    this.fit(no, { size: 10, color: WHITE }, W - M - 170, mid - 16, 170, true);
    this.y = H - h - 26;
    return this;
  }
  /** Three small columns: a grey word, a bold line and more lines under it. */
  facts3(columns: [string, string[]][]) {
    const w = (W - 2 * M) / 3, top = this.y;
    let low = top;
    columns.forEach(([k, v], i) => {
      let y = top - 9;
      this.put(k.toUpperCase(), { size: 7.5, bold: true, color: MUTED }, M + i * w, y);
      y -= 16;
      v.filter(Boolean).forEach((text, n) => {
        const s: Style = n ? { size: 9.5, color: MUTED } : { size: 11.5, bold: true };
        for (const l of this.wrap(text, s, w - 14).slice(0, 2)) {
          this.put(l, s, M + i * w, y);
          y -= 14;
        }
      });
      low = Math.min(low, y);
    });
    this.y = low - 6;
    return this;
  }
  /** The one number that matters, with its state in a pill at the right. */
  hero(label: string, amount: string, sub: string, tone: Tone, state: string) {
    const [bg, fg] = TONE[tone], h = 88, top = this.y, s: Style = { size: 10.5, bold: true, color: WHITE }, pill = this.width(state, s) + 28;
    this.round(M, top, W - 2 * M, h, 14, bg);
    this.round(M, top, 6, h, 3, fg);
    this.put(this.clean(label), { size: 10, color: fg }, M + 22, top - 24);
    this.fit(amount, { size: 28, bold: true, color: fg }, M + 22, top - 53, W - 2 * M - pill - 60);
    this.fit(sub, { size: 9.5, color: fg }, M + 22, top - 72, W - 2 * M - pill - 60);
    this.round(W - M - 18 - pill, top - h / 2 + 13, pill, 26, 13, fg);
    this.put(this.clean(state), s, W - M - 18 - pill + 14, top - h / 2 - 4);
    this.y = top - h - 8;
    return this;
  }
  /** At the right under the lines; the last one is the result. */
  totals(rows: [string, string][]) {
    const w = 250, x = W - M - w;
    this.room(rows.length * 22 + 26);
    this.y -= 8;
    rows.forEach(([k, v], i) => {
      const last = i === rows.length - 1, s: Style = last ? { size: 12, bold: true, color: WHITE } : BODY, h = last ? 32 : 22;
      if (last) this.round(x, this.y, w, h, 9, NAVY);
      const base = this.y - h / 2 - s.size * 0.35;
      this.put(this.clean(k), s, x + 12, base);
      this.fit(v, s, x + 100, base, w - 112, true);
      this.y -= h;
    });
    this.y -= 6;
    return this;
  }
  /** How to pay: the QR code that opens any UPI app with the amount filled in, and the other ways. */
  pay(qr: Qr | null, title: string, lines: string[]) {
    const side = 96, tx = M + 18 + (qr ? side + 26 : 0), room = W - M - 18 - tx;
    const text = lines.flatMap((l) => this.wrap(l, { size: 9.5 }, room)), h = Math.max(qr ? side + 28 : 0, 46 + text.length * 14);
    this.room(h + 16);
    this.y -= 14;
    const top = this.y;
    this.round(M, top, W - 2 * M, h, 14, SOFT);
    if (qr) {
      this.round(M + 12, top - 8, side + 12, side + 12, 8, WHITE);
      this.squares(qr, M + 18, top - 14, side);
    }
    this.put(this.clean(title), { size: 13, bold: true }, tx, top - 28);
    text.forEach((l, i) => this.put(l, { size: 9.5 }, tx, top - 47 - i * 14));
    this.y = top - h - 4;
    return this;
  }
  /** At the foot of the last page. */
  footer(thanks: string, small = "This is a computer-generated document. No signature is needed.") {
    this.room(44);
    const mid = (text: string, s: Style, y: number) => this.put(this.clean(text), s, (W - this.width(text, s)) / 2, y);
    this.page.drawLine({ start: { x: M, y: 74 }, end: { x: W - M, y: 74 }, thickness: 0.7, color: LINE });
    mid(thanks, { size: 11, bold: true, color: BLUE }, 56);
    mid(small, SMALL, 43);
    this.page.drawRectangle({ x: 0, y: 0, width: W, height: 8, color: BLUE });
    return this;
  }
  /** A row starting with "=" is a total: bold, without the marker. */
  table(head: string[], rows: string[][], widths: number[], right: number[] = []) {
    this.y -= 8;
    const header = head.map((text, i) => ({ text, style: { ...BOLD, color: WHITE }, right: right.includes(i) }));
    this.row(header, widths, NAVY);
    for (const [n, r] of rows.entries()) {
      const b = r[0]?.startsWith("=");
      this.row(r.map((v, i) => ({ text: b && i === 0 ? v.slice(1) : v, style: b ? BOLD : BODY, right: right.includes(i) })), widths, n % 2 ? ZEBRA : undefined, header);
    }
    return this;
  }
  /** Two per line, five lines a page, each with a cutting line: QR code at the left, flat and meter number at the right. */
  stickers(list: ({ title: string; top: string; code: string } & Qr)[]) {
    const w = (W - 2 * M) / 2, h = (H - 2 * M) / 5, qr = 108;
    list.forEach((s, n) => {
      if (n && n % 10 === 0) this.newPage();
      const x = M + (n % 2) * w, top = H - M - Math.floor(n % 10 / 2) * h, tx = x + qr + 26, room = w - qr - 36;
      this.page.drawRectangle({ x, y: top - h, width: w, height: h, borderColor: MUTED, borderWidth: 0.7, borderDashArray: [4, 4] });
      this.squares(s, x + 14, top - 22, qr);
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
      if (header) this.row(header, widths, NAVY);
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
  const { PDFDocument, StandardFonts } = await import("npm:pdf-lib@1.17.1");
  const doc = await PDFDocument.create();
  let img: PDFImage | null = null;
  if (logo) img = await (logo[0] === 0x89 ? doc.embedPng(logo) : doc.embedJpg(logo)).catch(() => null);
  content(new Pdf(doc, await doc.embedFont(StandardFonts.Helvetica), await doc.embedFont(StandardFonts.HelveticaBold), img));
  return await doc.save();
}
