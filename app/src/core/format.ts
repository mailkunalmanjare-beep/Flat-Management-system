// Port of ui_kit/lib/src/format.dart and indianMobile() in phone_otp.dart.
import { lang } from './lang';
export const num = (v: unknown): number => (v == null || v === '' ? 0 : Number(v)); // display only, never for sums sent back
const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export const two = (n: number) => String(n).padStart(2, '0');

/** ₹ + Indian grouping; 2 decimals in details, 0 in lists and KPIs. */
export function inr(v: unknown, detail = false): string {
  const n = num(v), [i, d] = Math.abs(n).toFixed(detail ? 2 : 0).split('.');
  const head = i.length > 3 ? i.slice(0, -3).replace(/\B(?=(\d\d)+$)/g, ',') + ',' + i.slice(-3) : i;
  return (n < 0 && Number(`${i}.${d ?? 0}`) !== 0 ? '-' : '') + '₹' + head + (d ? '.' + d : '');
}

/** A plain date (yyyy-MM-dd) is that day everywhere; a timestamp is shown in the phone's time zone. */
export const toDate = (v: string | Date): Date => {
  if (v instanceof Date) return v;
  const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(v);
  return m ? new Date(+m[1], +m[2] - 1, +m[3]) : new Date(v);
};
export const isoDate = (d: Date) => `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}`;
export const isoMonth = (d: Date) => isoDate(d).slice(0, 7);
export const today = () => isoDate(new Date());
export const addDays = (iso: string, n: number) => { const d = toDate(iso); return isoDate(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)); };
export const daysBetween = (from: string, to: string) => Math.round((toDate(to).getTime() - toDate(from).getTime()) / 864e5);
export const fmtDate = (v: string | Date | null | undefined) => { if (!v) return '—'; const d = toDate(v); return `${two(d.getDate())} ${MON[d.getMonth()]} ${d.getFullYear()}`; };
export const fmtTime = (v: string | Date) => { const d = toDate(v), h = d.getHours(); return `${h % 12 || 12}:${two(d.getMinutes())} ${h < 12 ? 'AM' : 'PM'}`; };
export const fmtDateTime = (v: string | Date | null | undefined) => (v ? `${fmtDate(v)}, ${fmtTime(v)}` : '—');
/** "2026-12" → "Dec 2026". */
export const fmtPeriod = (p: string | null | undefined) => (p ? `${MON[+p.slice(5, 7) - 1]} ${p.slice(0, 4)}` : '—');
export const monthName = (p: string) => MON[+p.slice(5, 7) - 1];
/** 5 → "5th"; Hindi and Marathi write only the number. */
export const ordinal = (n: number) => lang.code !== 'en' ? String(n) : n + (n % 100 >= 11 && n % 100 <= 13 ? 'th' : ['th', 'st', 'nd', 'rd'][n % 10] ?? 'th');

/** "98765 43210", "+91 98765-43210", "09876543210" → "+919876543210"; null when it is no Indian mobile. */
export function indianMobile(input: string): string | null {
  let d = input.replace(/[\s()-]/g, '');
  if (d.startsWith('+91')) d = d.slice(3);
  else if (d.length === 12 && d.startsWith('91')) d = d.slice(2);
  else if (d.length === 11 && d.startsWith('0')) d = d.slice(1);
  return /^[6-9]\d{9}$/.test(d) ? '+91' + d : null;
}
/** +919822010001 → 98220 10001; anything else as stored. */
export const phoneLabel = (p: string) => { const d = p.replace(/^\+91/, ''); return /^\d{10}$/.test(d) ? `${d.slice(0, 5)} ${d.slice(5)}` : p; };
export const initials = (name: string) => { const p = name.trim().split(/\s+/).filter(Boolean); return p.length ? ([...p[0]][0] + (p.length > 1 ? [...p[p.length - 1]][0] : '')).toUpperCase() : '?'; };
/** A receipt number can hold a slash; a file name cannot. */
export const safeFileName = (n: string) => n.replace(/[\\/:*?"<>|]/g, '_');
