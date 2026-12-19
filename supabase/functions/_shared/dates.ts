// Business dates are "YYYY-MM-DD" text in Asia/Kolkata, months are "YYYY-MM"; both compare correctly as text.
export const clock = { now: () => new Date() };
const IST_MS = 5.5 * 3600_000; // India has no daylight saving
export const istDate = (t: Date | string) => new Date(new Date(t).getTime() + IST_MS).toISOString().slice(0, 10);
export const today = () => istDate(clock.now());
/** The instant of a wall-clock time in India. */
export const istInstant = (d: string, time = "00:00") => new Date(`${d}T${time}:00+05:30`);

export function addDays(d: string, n: number): string {
  const t = new Date(d + "T00:00:00Z");
  t.setUTCDate(t.getUTCDate() + n);
  return t.toISOString().slice(0, 10);
}
export function addMonths(month: string, n: number): string {
  const i = Number(month.slice(0, 4)) * 12 + Number(month.slice(5, 7)) - 1 + n;
  return String(Math.floor(i / 12)).padStart(4, "0") + "-" + String(i % 12 + 1).padStart(2, "0");
}
export const monthOf = (d: string) => d.slice(0, 7);
export const endOfMonth = (month: string) => addDays(addMonths(month, 1) + "-01", -1);
export function isDate(s: string): boolean {
  const t = /^\d{4}-\d\d-\d\d$/.test(s) ? new Date(s + "T00:00:00Z") : null;
  return t !== null && !isNaN(t.getTime()) && t.toISOString().slice(0, 10) === s;
}
const MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split(" ");
/** 05 Dec 2026 */
export const dmy = (d: string | null | undefined) => d ? `${d.slice(8, 10)} ${MONTHS[Number(d.slice(5, 7)) - 1]} ${d.slice(0, 4)}` : "—";
/** Dec 2026 */
export const monthName = (m: string) => `${MONTHS[Number(m.slice(5, 7)) - 1]} ${m.slice(0, 4)}`;
