// Ported from MoneyTests.java, InvoiceCalculatorTests.java, InvoiceStatusTests.java.
import assert from "node:assert/strict";
import { documentNumber, financialYear, inr, mulPaise, paise, rupees } from "../_shared/money.ts";
import { addDays, addMonths, dmy, endOfMonth } from "../_shared/dates.ts";
import { inflateSync } from "node:zlib";
import { buildPdf, qrOf } from "../_shared/pdf.ts";
import { dueFor, firstBillPeriods, generationDate, invoiceStatus, manualLine, monthlyLines, total } from "../_shared/calc.ts";

Deno.test("financial year starts in April", () => {
  assert.equal(financialYear("2026-12-03"), "2026-27");
  assert.equal(financialYear("2027-03-31"), "2026-27");
  assert.equal(financialYear("2027-04-01"), "2027-28");
  assert.equal(financialYear("2099-04-01"), "2099-00");
});
Deno.test("document number is padded", () => {
  assert.equal(documentNumber("INV", "2026-27", 1), "INV/2026-27/0001");
  assert.equal(documentNumber("INV", "2026-27", 12345), "INV/2026-27/12345");
});
Deno.test("Indian grouping", () => {
  assert.equal(inr(paise("125000")), "₹1,25,000.00");
  assert.equal(inr(paise("2775550.5")), "₹27,75,550.50");
  assert.equal(inr(paise(999)), "₹999.00");
  assert.equal(inr(paise("-1500")), "-₹1,500.00");
  assert.equal(inr(5), "₹0.05");
});
Deno.test("money rounds half up on the decimal text, never on binary floats", () => {
  assert.equal(paise("10.005"), 1001);
  assert.equal(paise(1.005), 101); // Math.round(1.005 * 100) gives 100
  assert.equal(paise("-10.005"), -1001);
  assert.equal(paise("0.004"), 0);
  assert.equal(paise(1e-7), 0);
  assert.equal(rupees(101), "1.01");
  assert.equal(rupees(-5), "-0.05");
  assert.throws(() => paise("abc"));
  assert.throws(() => paise(NaN));
  assert.equal(mulPaise("955", "2.35"), 224425);
});
Deno.test("calendar helpers", () => {
  assert.equal(addDays("2026-12-31", 1), "2027-01-01");
  assert.equal(addDays("2027-03-01", -1), "2027-02-28");
  assert.equal(addMonths("2026-12", 1), "2027-01");
  assert.equal(addMonths("2026-01", -1), "2025-12");
  assert.equal(endOfMonth("2028-02"), "2028-02-29");
  assert.equal(dmy("2026-12-05"), "05 Dec 2026");
  assert.equal(dmy(null), "—");
});
Deno.test("pdf builds, also with text the font cannot print and more than one page", async () => {
  const rows = Array.from({ length: 80 }, (_, i) => ["नाम ₹ row " + i, "1"]);
  const pdf = await buildPdf((p) => p.title("Invoice").table(["A", "B"], [...rows, ["=Total", "1"]], [3, 1], [1]));
  assert.equal(new TextDecoder().decode(pdf.slice(0, 4)), "%PDF");
});

const RENT = 1500000;
const rule = (chargeType: string, calc: string, rate: string, label: string | null, activeFrom = "2026-01-01", activeTo: string | null = null) =>
  ({ chargeType, calc, rate, label, activeFrom, activeTo });

Deno.test("ADR-040: the move-in month is the full rent, due on the move-in day", () => {
  const lines = monthlyLines("2026-12", 5, "2026-12-08", null, 300000, null, []);
  assert.deepEqual(lines, [{ chargeType: "RENT", description: "Rent Dec 2026", qty: "1", rate: 300000, amount: 300000 }]);
  assert.equal(dueFor("2026-12", 5, "2026-12-08"), "2026-12-08");
  assert.equal(dueFor("2027-01", 5, "2026-12-08"), "2027-01-05");
  assert.equal(dueFor("2026-12", 5, "2026-12-02"), "2026-12-05");
});
Deno.test("full month with charges, rounded per line", () => {
  const lines = monthlyLines("2026-12", 5, "2026-01-01", null, RENT, "955.00", [
    rule("MAINTENANCE", "PER_SQFT", "2.35", null),
    rule("PARKING", "FIXED", "500.00", "Car parking"),
    rule("WATER", "PER_UNIT", "12.00", null),
    rule("OTHER", "FIXED", "100.00", "Old", "2025-01-01", "2025-12-31"),
  ]);
  assert.deepEqual(lines.map((l) => l.amount), [1500000, 224425, 50000]);
  assert.equal(lines[1].description, "Maintenance (955 sq ft × 2.35) Dec 2026");
  assert.equal(lines[2].description, "Car parking Dec 2026");
  assert.equal(total(lines), 1774425);
});
Deno.test("last month is full or nothing, by the due date", () => {
  assert.equal(monthlyLines("2027-02", 5, "2026-01-01", "2027-02-14", 1000000, null, [])[0].amount, 1000000);
  assert.deepEqual(monthlyLines("2027-02", 15, "2026-01-01", "2027-02-14", 1000000, null, []), []);
  assert.equal(monthlyLines("2026-12", 5, "2026-12-08", "2026-12-24", 1000000, null, []).length, 1);
  assert.deepEqual(monthlyLines("2027-01", 5, "2026-12-08", "2026-12-24", 1000000, null, []), []);
  assert.deepEqual(monthlyLines("2026-10", 5, "2026-11-01", null, RENT, null, []), []);
});
Deno.test("generation date follows each lease's payment day", () => {
  assert.equal(generationDate("2027-01", 5, "2026-01-01", 5), "2026-12-31");
  assert.equal(generationDate("2026-12", 5, "2026-12-28", 5), "2026-12-23");
  assert.equal(generationDate("2026-12", 10, "2026-01-01", 5), "2026-12-05");
  assert.equal(generationDate("2026-12", 28, "2026-01-01", 3), "2026-12-25");
});
Deno.test("first bill only for months whose generation date has come", () => {
  const t = "2026-12-20";
  assert.deepEqual(firstBillPeriods(t, t, 5, 5), ["2026-12"]);
  assert.deepEqual(firstBillPeriods("2026-12-31", t, 5, 5), ["2026-12", "2027-01"]);
  assert.deepEqual(firstBillPeriods(t, "2026-12-01", 25, 5), ["2026-12"]);
  assert.deepEqual(firstBillPeriods(t, "2026-12-01", 28, 0), []);
  assert.deepEqual(firstBillPeriods(t, "2026-12-21", 5, 5), []);
});
Deno.test("status: OVERDUE the day after due date + grace, PAID when nothing is left", () => {
  const s = (totalP: number, paid: number, today: string) => invoiceStatus(totalP, paid, "2026-12-05", 3, today);
  assert.equal(s(1540000, 0, "2026-12-08"), "UNPAID");
  assert.equal(s(1540000, 0, "2026-12-09"), "OVERDUE");
  assert.equal(s(1540000, 500050, "2026-12-06"), "PARTIAL");
  assert.equal(s(1540000, 500050, "2026-12-15"), "OVERDUE");
  assert.equal(s(1540000, 1540000, "2027-01-30"), "PAID");
});
Deno.test("manual line = qty × rate, half up", () => {
  const l = manualLine("WATER", " Water 125 units ", "125", "0.333");
  assert.deepEqual(l, { chargeType: "WATER", description: "Water 125 units", qty: "125", rate: 33, amount: 4163 });
});
/** The words drawn on the pages (standard fonts are written as hex strings). */
const words = (pdf: Uint8Array) => {
  const s = new TextDecoder("latin1").decode(pdf), out: string[] = [];
  for (const m of s.matchAll(/stream\r?\n/g)) {
    const at = m.index! + m[0].length;
    if (s.slice(m.index! - 3, m.index!) === "end") continue;
    try {
      for (const h of inflateSync(pdf.slice(at, s.indexOf("endstream", at))).toString("latin1").matchAll(/<([0-9A-F]+)> Tj/g)) out.push(Buffer.from(h[1], "hex").toString("latin1"));
    } catch { /* a font or a picture */ }
  }
  return out;
};
Deno.test("bill design: what to pay, the lines, the totals and how to pay (P1-BILL-09)", async () => {
  const pdf = await buildPdf((p) =>
    p.letterhead("Asha Homes", "INVOICE", "INV/2026-27/0001")
      .facts3([["Billed to", ["Ravi Kumar", "A-101"]], ["Bill for", ["Dec 2026"]], ["Pay by", ["10 Dec 2026"]]])
      .hero("Amount to pay", "Rs 15,000.00", "Please pay by 10 Dec 2026", "due", "TO PAY")
      .table(["Item", "Amount"], Array.from({ length: 60 }, (_, i) => ["Line " + i, "Rs 1"]), [3, 1], [1])
      .totals([["Total", "Rs 15,000.00"], ["Balance due", "Rs 15,000.00"]])
      .pay(qrOf("upi://pay?pa=asha@upi"), "Scan and pay", ["UPI: asha@upi"])
      .footer("Thank you"));
  const w = words(pdf);
  for (const x of ["Asha Homes", "INVOICE", "INV/2026-27/0001", "Ravi Kumar", "TO PAY", "Line 59", "Balance due", "Scan and pay", "UPI: asha@upi", "Thank you"]) assert.ok(w.includes(x), x);
});
Deno.test("a UPI QR code has squares", () => {
  const q = qrOf("upi://pay?pa=a@b");
  assert.ok(q.size >= 21 && q.dark(0, 0));
});
