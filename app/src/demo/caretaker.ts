// What the caretaker's app gets in the demo: worked out from the same sample building the owner sees, so cash taken here shows at the owner's too.
import { fmtDate, num, today } from '../core/format';
import type { Rec } from '../core/money';

export const CARETAKER = { id: 'c0000000-0000-4000-8000-000000000001', name: 'Raju Pawar', phone: '+919822010077' };
type Tables = Record<string, Rec[]>;
const label = (f?: Rec) => (f ? (f.blocks ? `${f.blocks.name}-${f.number}` : f.number) : null), open = (i: Rec) => ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(i.status);
const taken = (l: Tables) => l.payments.filter((p) => p.created_by === CARETAKER.id);
export function caretakerHome(l: Tables): Rec {
  const cash = taken(l), now = cash.filter((p) => p.paid_at.slice(0, 10) === new Date().toISOString().slice(0, 10));
  return {
    rate: l.org_settings[0].electricity_rate ?? 8.5, today: { amount: now.reduce((n, p) => n + p.amount, 0), count: now.length },
    flats: l.flats.map((f) => {
      const lease = l.leases.find((x) => x.flat_id === f.id && x.status === 'ACTIVE'), o = l.occupants.find((x) => x.id === lease?.occupant_id) ?? lease?.occupants, m = f.meter_readings?.[0];
      const bills = lease ? l.invoices.filter((i) => i.flat_id === f.id && open(i)).reverse().map((i) => ({ no: i.invoice_no, kind: i.kind ?? 'MONTHLY', period: i.period ?? null, dueDate: i.due_date, balance: num(i.total) - num(i.amount_paid) })) : [];
      return { id: f.id, label: label(f), property: f.properties.name, tenant: o?.name ?? null, phone: o?.phone ?? null, language: 'en', due: bills.reduce((n, b) => n + b.balance, 0), bills, lastReading: m?.reading ?? null, lastUnits: m?.units ?? null, lastReadOn: m?.read_on ?? null, readThisMonth: !!m?.read_on.startsWith(today().slice(0, 7)) };
    }),
    complaints: l.complaints.filter((c) => ['OPEN', 'IN_PROGRESS', 'REOPENED'].includes(c.status)).map((c) => ({ id: c.id, title: c.title, description: c.description ?? null, category: c.category, priority: c.priority, status: c.status, preferredVisit: c.preferred_visit ?? null, createdAt: c.created_at, flat: label(l.flats.find((f) => f.id === c.flat_id)), property: c.properties?.name, tenant: l.occupants.find((o) => o.flat_id === c.flat_id && o.status === 'ACTIVE')?.name ?? null, phone: c.flat_id ? '+919822010001' : null, fileKeys: [] })),
    payments: cash.map((p) => ({ id: p.id, amount: p.amount, receiptNo: p.receipt_no, paidAt: p.paid_at, flat: label(p.flats), tenant: l.occupants.find((o) => o.flat_id === p.flat_id)?.name ?? null })),
  };
}
export function caretakerCash(l: Tables, b: Rec): Rec {
  let left = num(b.amount);
  const bills = l.invoices.filter((i) => i.flat_id === b.flatId && open(i)).reverse(), due = bills.reduce((n, i) => n + num(i.total) - num(i.amount_paid), 0), n = 40 + taken(l).length;
  if (left > due) throw new Error('More than is due.');
  for (const i of bills) { const x = Math.min(left, num(i.total) - num(i.amount_paid)); i.amount_paid = num(i.amount_paid) + x; left -= x; if (i.amount_paid >= num(i.total)) i.status = 'PAID'; else if (x) i.status = 'PARTIAL'; }
  const p = { id: 'ck' + n, invoice_id: bills[0].id, flat_id: b.flatId, type: 'INVOICE', amount: num(b.amount), mode: 'CASH', source: 'MANUAL', paid_at: new Date().toISOString(), receipt_no: `RCT/2026/00${n}`, reverses_payment_id: null, created_by: CARETAKER.id, flats: l.flats.find((f) => f.id === b.flatId) };
  l.payments.unshift(p);
  return { id: p.id, receiptNo: p.receipt_no, amount: p.amount, mode: 'CASH', left: due - p.amount };
}
/** The owner's side. */
export function caretakersApi(l: Tables, method: string, path: string, b: Rec = {}): unknown {
  const id = path.split('/')[2];
  if (method === 'GET') return l.caretakers.map((k) => ({ ...k, collected: taken(l).filter(() => k.id === CARETAKER.id).reduce((n, p) => n + p.amount, 0) }));
  if (path.endsWith('/password')) return { id, password: 'RAJU4827' };
  if (method === 'DELETE') { l.caretakers = l.caretakers.filter((k) => k.id !== id); return {}; }
  if (method === 'PUT') { Object.assign(l.caretakers.find((k) => k.id === id)!, b); return {}; }
  const k = { id: 'ck' + (l.caretakers.length + 1), ...b, lastLoginAt: null, createdAt: fmtDate(today()) };
  l.caretakers.push(k);
  return { id: k.id, password: 'KMPT4827' };
}

/** Drawn pictures for the room photos: the same place before and after. */
const DRAW: Record<string, string> = {
  WALLS: '<rect width="300" height="200" fill="#F3E3C8"/><rect y="170" width="300" height="30" fill="#B98B5E"/><rect x="95" y="45" width="110" height="70" fill="#fff" stroke="#8A6A45" stroke-width="6"/><path d="M95 115l35-35 25 22 18-14 32 27z" fill="#7FB08A"/>',
  FAN: '<rect width="300" height="200" fill="#E7EEF7"/><path d="M150 0v70" stroke="#6B7280" stroke-width="8"/><g fill="#8C5A34"><ellipse cx="80" cy="88" rx="66" ry="12"/><ellipse cx="220" cy="88" rx="66" ry="12"/><ellipse cx="150" cy="106" rx="16" ry="26"/></g><circle cx="150" cy="84" r="22" fill="#C9A26B"/>',
  TAPS: '<rect width="300" height="200" fill="#D8ECEF"/><path d="M0 50h300M0 100h300M75 0v130M150 0v130M225 0v130" stroke="#fff" stroke-width="3"/><path d="M110 60h70a22 22 0 0122 22v24h-24V86h-68z" fill="#8A94A3"/><rect x="130" y="36" width="34" height="24" rx="6" fill="#6B7280"/><rect x="50" y="140" width="200" height="60" rx="16" fill="#fff" stroke="#B8C2CC" stroke-width="4"/>',
};
const MARK: Record<string, string> = { WALLS: '<path d="M235 20l-14 34 18 20-16 38 12 26" stroke="#7A5230" stroke-width="5" fill="none"/>', FAN: '', TAPS: '<path d="M190 112q-9 16 0 20 9-4 0-20z" fill="#2F7DD1"/>' };
export const roomPicture = (key: string) => { const [, place, stage] = key.split('/'); return DRAW[place] && `data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 200" preserveAspectRatio="xMidYMid slice" width="600" height="400">${DRAW[place]}${stage === 'OUT' ? MARK[place] : ''}</svg>`)}`; };
