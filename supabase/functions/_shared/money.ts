// Port of common/Money.java. Amounts are whole paise (integers) in code and numeric(12,2) text in SQL.
type Dec = { n: bigint; s: number };

function dec(v: string | number): Dec {
  const m = /^\s*(-?)(\d+)(?:\.(\d*))?(?:e([+-]?\d+))?\s*$/i.exec(String(v));
  if (!m) throw new Error("not a number: " + v);
  let n = BigInt(m[2] + (m[3] ?? "")), s = (m[3] ?? "").length - Number(m[4] ?? 0);
  if (s < 0) [n, s] = [n * 10n ** BigInt(-s), 0];
  return { n: m[1] ? -n : n, s };
}
/** Half up (away from zero), like BigDecimal HALF_UP. */
function toPaise({ n, s }: Dec): number {
  if (s <= 2) return Number(n * 10n ** BigInt(2 - s));
  const d = 10n ** BigInt(s - 2), a = n < 0n ? -n : n, q = (a * 2n + d) / (d * 2n);
  return Number(n < 0n ? -q : q);
}
export const paise = (v: string | number): number => toPaise(dec(v));
/** a × b rounded half up once, e.g. area × rate. */
export function mulPaise(a: string | number, b: string | number): number {
  const x = dec(a), y = dec(b);
  return toPaise({ n: x.n * y.n, s: x.s + y.s });
}
/** "1500.05", for SQL numeric parameters. */
export function rupees(p: number): string {
  const a = Math.abs(p);
  return (p < 0 ? "-" : "") + Math.floor(a / 100) + "." + String(a % 100).padStart(2, "0");
}
/** Plain number for JSON answers: 1500.05. */
export const num = (p: number): number => Number(rupees(p));
/** 2 decimals or a missing value → paise; null stays null. */
export const paiseOrNull = (v: string | number | null | undefined) => v == null ? null : paise(v);

/** ₹1,25,000.00 with Indian digit grouping. */
export function inr(p: number): string {
  const [w, f] = rupees(Math.abs(p)).split(".");
  const head = w.slice(0, -3), tail = w.slice(-3);
  return (p < 0 ? "-" : "") + "₹" + (head ? head.replace(/\B(?=(\d{2})+$)/g, ",") + "," : "") + tail + "." + f;
}
/** For PDFs and SMS: Rs. 1,25,000.00 */
export const rs = (p: number) => inr(p).replace("₹", "Rs. ");

/** 2026-12-03 → "2026-27". */
export function financialYear(d: string): string {
  const y = Number(d.slice(0, 4)), start = Number(d.slice(5, 7)) >= 4 ? y : y - 1;
  return start + "-" + String((start + 1) % 100).padStart(2, "0");
}
export const documentNumber = (prefix: string, fy: string, n: number) => `${prefix}/${fy}/${String(n).padStart(4, "0")}`;
