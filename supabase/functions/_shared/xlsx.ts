// The little bit of .xlsx we need: write one sheet, read the first sheet as text. (exceljs is 32 MB; a function may be 20 MB.)
import { strFromU8, strToU8, unzipSync, zipSync } from "npm:fflate@0.8.4";

export const XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
export type Cell = string | number | null | { money: number } | { date: string } | { bold: string };
const esc = (s: string) =>
  s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]!)
    // deno-lint-ignore no-control-regex
    .replace(/[\x00-\x08\x0b\x0c\x0e-\x1f\ufffe\uffff]/g, "");
const NS = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"';
const REL = "http://schemas.openxmlformats.org/officeDocument/2006/relationships";
const PKG = "http://schemas.openxmlformats.org/package/2006";
const ML = "application/vnd.openxmlformats-officedocument.spreadsheetml";
const colName = (i: number): string => (i >= 26 ? colName(Math.floor(i / 26) - 1) : "") + String.fromCharCode(65 + i % 26);

export function writeXlsx(sheet: string, rows: Cell[][]): Uint8Array {
  const width: number[] = [];
  const text = (v: string, s = 0) => `t="inlineStr" s="${s}"><is><t xml:space="preserve">${esc(v)}</t></is>`;
  const cell = (c: Exclude<Cell, null>): [string, number] => {
    if (typeof c === "number") return [`s="0"><v>${c}</v>`, String(c).length];
    if (typeof c === "string") return [text(c), c.length];
    if ("money" in c) return [`s="1"><v>${c.money}</v>`, c.money.toFixed(2).length + 3];
    if ("date" in c) return [`s="2"><v>${Date.parse(c.date + "T00:00:00Z") / 86400000 + 25569}</v>`, 11];
    return [text(c.bold, 3), c.bold.length];
  };
  const body = rows.map((r, y) =>
    `<row r="${y + 1}">` + r.map((c, x) => {
      if (c === null || c === "") return "";
      const [xml, len] = cell(c);
      if (r.length > 1) width[x] = Math.max(width[x] ?? 8, Math.min(len + 2, 60)); // a lone cell is a title: it may overflow
      return `<c r="${colName(x)}${y + 1}" ${xml}</c>`;
    }).join("") + "</row>"
  ).join("");
  const cols = width.length
    ? `<cols>${Array.from(width, (w, i) => `<col min="${i + 1}" max="${i + 1}" width="${w ?? 8}" customWidth="1"/>`).join("")}</cols>`
    : "";
  const money = "[&gt;=10000000]##\\,##\\,##\\,##0.00;[&gt;=100000]##\\,##\\,##0.00;##,##0.00"; // Indian grouping
  const xf = (fmt: number, font = 0) =>
    `<xf numFmtId="${fmt}" fontId="${font}" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1"/>`;
  const name = esc(sheet.replace(/[\\/?*:[\]]/g, " ").slice(0, 31));
  const parts: Record<string, string> = {
    "[Content_Types].xml": `<Types xmlns="${PKG}/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>` +
      `<Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="${ML}.sheet.main+xml"/>` +
      `<Override PartName="/xl/worksheets/sheet1.xml" ContentType="${ML}.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="${ML}.styles+xml"/></Types>`,
    "_rels/.rels": `<Relationships xmlns="${PKG}/relationships"><Relationship Id="rId1" Type="${REL}/officeDocument" Target="xl/workbook.xml"/></Relationships>`,
    "xl/workbook.xml": `<workbook ${NS} xmlns:r="${REL}"><sheets><sheet name="${name}" sheetId="1" r:id="rId1"/></sheets></workbook>`,
    "xl/_rels/workbook.xml.rels": `<Relationships xmlns="${PKG}/relationships"><Relationship Id="rId1" Type="${REL}/worksheet" Target="worksheets/sheet1.xml"/>` +
      `<Relationship Id="rId2" Type="${REL}/styles" Target="styles.xml"/></Relationships>`,
    "xl/styles.xml": `<styleSheet ${NS}><numFmts count="2"><numFmt numFmtId="164" formatCode="${money}"/><numFmt numFmtId="165" formatCode="dd-mmm-yyyy"/></numFmts>` +
      `<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>` +
      `<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>` +
      `<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>` +
      `<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>` +
      `<cellXfs count="4">${xf(0)}${xf(164)}${xf(165)}${xf(0, 1)}</cellXfs></styleSheet>`,
    "xl/worksheets/sheet1.xml": `<worksheet ${NS}>${cols}<sheetData>${body}</sheetData></worksheet>`,
  };
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  return zipSync(Object.fromEntries(Object.entries(parts).map(([k, v]) => [k, strToU8(head + v)])));
}

const NAMED: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" };
const unesc = (s: string) =>
  s.replace(/&(?:#x([0-9a-f]+)|#(\d+)|(\w+));/gi, (_, h, d, n) => h ? String.fromCodePoint(parseInt(h, 16)) : d ? String.fromCodePoint(Number(d)) : NAMED[n] ?? "");
const texts = (xml: string) =>
  [...xml.replace(/<(?:\w+:)?rPh[\s>][\s\S]*?<\/(?:\w+:)?rPh>/g, "").matchAll(/<(?:\w+:)?t(?:\s[^>]*)?>([\s\S]*?)<\/(?:\w+:)?t>/g)].map((m) => unesc(m[1])).join("");
/** Elements of one kind as [attributes, inner xml]; handles <x/> and prefixes like <x:row>. */
function* elements(xml: string, tag: string): Generator<[string, string]> {
  const re = new RegExp(`<(?:\\w+:)?${tag}(\\s[^>]*?)?(?:/>|>([\\s\\S]*?)</(?:\\w+:)?${tag}>)`, "g");
  for (const m of xml.matchAll(re)) yield [m[1] ?? "", m[2] ?? ""];
}

/** The first sheet as trimmed text; rows[0] is Excel row 1 and missing rows are []. Throws when it is not an .xlsx file. */
export function readXlsx(bytes: Uint8Array): string[][] {
  const zip = unzipSync(bytes, {
    filter: (f) => {
      if (f.originalSize > 30_000_000) throw new Error("too large");
      return /^xl\/(workbook\.xml|_rels\/|sharedStrings|worksheets\/)/.test(f.name);
    },
  });
  const part = (n: string) => zip[n] ? strFromU8(zip[n]) : "";
  const rid = /<(?:\w+:)?sheet\s[^>]*?r:id="([^"]+)"/.exec(part("xl/workbook.xml"))?.[1];
  const rel = [...elements(part("xl/_rels/workbook.xml.rels"), "Relationship")].find(([a]) => a.includes(`Id="${rid}"`))?.[0];
  const target = /Target="([^"]+)"/.exec(rel ?? "")?.[1]?.replace(/^\/?(xl\/)?/, "xl/");
  const sheet = target ? part(target) : "";
  if (!sheet) throw new Error("no sheet");
  const shared = [...elements(part("xl/sharedStrings.xml"), "si")].map(([, inner]) => texts(inner));
  const rows: string[][] = [];
  let next = 1;
  for (const [attrs, inner] of elements(sheet, "row")) {
    const y = Number(/\sr="(\d+)"/.exec(attrs)?.[1] ?? next);
    if (y < 1 || y > 100_000) throw new Error("too many rows");
    next = y + 1;
    const row: string[] = [];
    for (const [a, cell] of elements(inner, "c")) {
      const ref = /\sr="([A-Z]+)\d+"/.exec(a)?.[1], t = /\st="(\w+)"/.exec(a)?.[1];
      const x = ref ? [...ref].reduce((n, ch) => n * 26 + ch.charCodeAt(0) - 64, 0) - 1 : row.length;
      if (x > 200) continue;
      const v = unesc([...elements(cell, "v")][0]?.[1] ?? "");
      const value = t === "s" ? shared[Number(v)] ?? "" : t === "inlineStr" ? texts(cell) : t || v === "" ? v : String(Number(v));
      row[x] = value.trim();
    }
    rows[y - 1] = Array.from(row, (v) => v ?? "");
  }
  return Array.from(rows, (r) => r ?? []);
}
