// Ported from frontend/packages/*/test and apps/{admin_web,resident_app,ops_web}/test (rules, redirect).
import { fmtDate, fmtPeriod, indianMobile, inr, isoDate, ordinal } from '../src/core/format';
import { billMonth, moneyTotals, monthTracker } from '../src/core/money';
import { Rules } from '../src/core/rules';
import { ApiClient, ApiFailure } from '../src/core/api';
import { matchRoute, Nav } from '../src/core/nav';
import { ownerRedirect, tenantRedirect, opsRedirect, opsStatus } from '../src/core/redirects';

test('money uses ₹ and Indian grouping', () => {
  expect(inr(125000)).toBe('₹1,25,000');
  expect(inr('125000.5', true)).toBe('₹1,25,000.50');
  expect(inr(null)).toBe('₹0');
  expect(inr(12345678.9, true)).toBe('₹1,23,45,678.90');
  expect(inr(-1500)).toBe('-₹1,500');
  expect(inr(999)).toBe('₹999');
});
test('dates, periods, ordinals', () => {
  expect(fmtDate('2026-12-05')).toBe('05 Dec 2026');
  expect(fmtDate(null)).toBe('—');
  expect(fmtPeriod('2026-12')).toBe('Dec 2026');
  expect(isoDate(new Date(2026, 0, 9))).toBe('2026-01-09');
  expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 28].map(ordinal)).toEqual(['1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '28th']);
});
test('Indian mobile numbers become E.164', () => {
  for (const s of ['98765 43210', '+91 98765-43210', '919876543210', '09876543210']) expect(indianMobile(s)).toBe('+919876543210');
  expect(indianMobile('12345 67890')).toBeNull();
  expect(indianMobile('98765')).toBeNull();
});
test('form rules', () => {
  expect(['abc12345', 'abcdefgh', '12345678', 'ab1'].map(Rules.password)).toEqual([true, false, false, false]);
  expect([Rules.prefix('INV-26'), Rules.prefix('inv'), Rules.upi(''), Rules.upi('asha@okaxis'), Rules.upi('asha')]).toEqual([true, false, true, true, false]);
});

const bill = (id: string, period: string | null, due: string, total: number, paid: number, status: string, kind = 'MONTHLY') => ({ id, kind, period, due_date: due, grace_days: 3, total, amount_paid: paid, status });
const pay = (id: string, inv: string | null, at: string, amount: number, type = 'INVOICE', reverses: string | null = null) => ({ id, invoice_id: inv, type, paid_at: at, amount, receipt_no: `R-${id}`, reverses_payment_id: reverses });
const today = new Date(2026, 11, 20);
const bills = [
  bill('jan', '2026-01', '2026-01-05', 13500, 13500, 'PAID'), bill('feb', '2026-02', '2026-02-05', 13500, 13500, 'PAID'),
  bill('mar', '2026-03', '2026-03-05', 13500, 5000, 'OVERDUE'), bill('nov', '2026-11', '2026-11-05', 13500, 4000, 'PARTIAL'),
  bill('dec', '2026-12', '2026-12-25', 13500, 0, 'UNPAID'), bill('fix', null, '2026-12-28', 2000, 0, 'UNPAID', 'ADHOC'), bill('old', '2026-04', '2026-04-05', 9000, 0, 'CANCELLED'),
];
const pays = [
  pay('p1', 'jan', '2026-01-04T10:00:00Z', 13500), pay('p2', 'feb', '2026-02-20T10:00:00Z', 13500), pay('p3', 'mar', '2026-03-04T10:00:00Z', 5000),
  pay('p4', 'nov', '2026-11-04T10:00:00Z', 4000), pay('p5', 'nov', '2026-11-06T10:00:00Z', 1000), pay('r5', 'nov', '2026-11-07T10:00:00Z', 1000, 'REVERSAL', 'p5'),
  pay('d1', null, '2026-01-01T10:00:00Z', 27000, 'DEPOSIT'),
];
test('month states, late payment, cancelled bills and ad hoc bills', () => {
  const rows = monthTracker(2026, bills, pays, today);
  expect([rows[0].state, rows[0].late]).toEqual(['paid', false]);
  expect([rows[1].state, rows[1].late]).toEqual(['paid', true]);
  expect([rows[2].state, rows[2].balance]).toEqual(['overdue', 8500]);
  expect(rows[3].state).toBe('noBill');
  expect([rows[10].state, rows[10].paidOn]).toEqual(['overdue', '2026-11-04']);
  expect([rows[11].billed, rows[11].state]).toEqual([15500, 'upcoming']);
  expect(monthTracker(2027, bills, pays, today)[0].state).toBe('upcoming');
  expect(billMonth(bills[5])).toBe('2026-12');
});
test('totals: deposit and reversals are not paid rent; pending and overdue never overlap', () => {
  expect(moneyTotals(2026, bills, pays, today)).toEqual({ paidThisYear: 36000, overdue: 18000, pending: 15500 });
});

const server = (status: number, body = '', seen: any[] = []) => {
  const auth = { token: 'old', async get() { return this.token; }, async refresh() { this.token = 'new'; return this.token; } };
  const f = async (url: string, init: any) => {
    seen.push([url, init]);
    const s = typeof status === 'number' ? (status === 401 && init.headers.Authorization === 'Bearer new' ? 200 : status) : 200;
    return new Response(s === 204 ? null : body, { status: s, headers: body ? { 'content-type': 'application/json' } : {} });
  };
  return new ApiClient('http://api', auth, f as any);
};
test('204 is a success, JSON is returned, API errors keep code and message', async () => {
  expect(await server(204).put('/blocks/1', { name: 'B' })).toEqual({});
  expect(await server(204).delete('/flats/1')).toEqual({});
  expect(await server(201, '{"id":"x"}').post('/flats', {})).toEqual({ id: 'x' });
  await expect(server(409, '{"code":"BLOCK_HAS_FLATS","message":"Move them"}').delete('/blocks/1')).rejects.toMatchObject({ code: 'BLOCK_HAS_FLATS', message: 'Move them' });
  await expect(server(409, '{"code":"X","message":"m"}').getBytes('/a.pdf')).rejects.toMatchObject({ code: 'X' });
  await expect(server(502, '<html>').get('/x')).rejects.toBeInstanceOf(ApiFailure);
  await expect(server(502, '<html>').get('/x')).rejects.toMatchObject({ code: 'NETWORK' });
});
test('a 401 refreshes the session once; queries skip empty values; the idempotency key is sent', async () => {
  const seen: any[] = [];
  expect(await server(401, '{"a":1}', seen).get('/me', { flatId: 'f 1', x: null })).toEqual({ a: 1 });
  expect(seen.map((s) => [s[0], s[1].headers.Authorization])).toEqual([['http://api/me?flatId=f%201', 'Bearer old'], ['http://api/me?flatId=f%201', 'Bearer new']]);
  const s2: any[] = [];
  await server(201, '{}', s2).post('/payments', { a: 1 }, 'key-1');
  expect(s2[0][1].headers['Idempotency-Key']).toBe('key-1');
});
test('a file is sent as multipart form data', async () => {
  const seen: any[] = [];
  await server(200, '{}', seen).postFile('/flats/import', 'a "b".xlsx', new Uint8Array([1, 2, 255]));
  const { headers, body } = seen[0][1];
  const form = await new Response(body, { headers: { 'content-type': headers['Content-Type'] } }).text();
  expect(headers['Content-Type']).toMatch(/^multipart\/form-data; boundary=/);
  expect(form).toContain('name="file"; filename="a _b_.xlsx"');
  expect([...(body as Uint8Array)].join(',')).toContain('13,10,13,10,1,2,255,13,10');
});

test('routes: exact before parameters, query kept', () => {
  const table = { '/': 1, '/complaints/:id': 2, '/complaints/new': 3 };
  expect(matchRoute(table, '/complaints/new')).toMatchObject({ value: 3 });
  expect(matchRoute(table, '/complaints/42?x=1')).toMatchObject({ value: 2, id: '42' });
  expect(matchRoute(table, '/complaints/42?x=1')!.query.x).toBe('1');
  expect(matchRoute(table, '/nothing')).toBeNull();
});
test('go replaces the pages, push adds one, back returns or goes to the parent', () => {
  const n = new Nav(null); n.parentOf = (p) => (p === '/' ? null : '/');
  n.go('/bills'); n.push('/notifications');
  expect(n.stack.map((e) => e.path)).toEqual(['/bills', '/notifications']);
  expect(n.back()).toBe(true); expect(n.path).toBe('/bills');
  expect(n.back()).toBe(true); expect(n.path).toBe('/');
  expect(n.back()).toBe(false);
});

test('owner pages by session', () => {
  expect(['/', '/forgot-password', '/signup', '/onboarding'].map((p) => ownerRedirect('signedOut', false, p))).toEqual(['/login', null, '/login', '/login']);
  expect([ownerRedirect('needsOnboarding', false, '/'), ownerRedirect('needsMfa', false, '/'), ownerRedirect('needsMfa', false, '/mfa'), ownerRedirect('ready', false, '/mfa')]).toEqual(['/onboarding', '/mfa', null, '/']);
  expect(['/login', '/onboarding', '/', '/reset-password'].map((p) => ownerRedirect('ready', false, p))).toEqual(['/', '/', null, '/']);
  expect([ownerRedirect('ready', true, '/'), ownerRedirect('ready', true, '/reset-password')]).toEqual(['/reset-password', null]);
});
test('tenant pages by session', () => {
  expect([tenantRedirect('signedOut', '/bills'), tenantRedirect('signedOut', '/login'), tenantRedirect('noInvite', '/'), tenantRedirect('notResident', '/bills'), tenantRedirect('noInvite', '/no-access')]).toEqual(['/login', null, '/no-access', '/no-access', null]);
  expect([tenantRedirect('ready', '/login'), tenantRedirect('ready', '/no-access'), tenantRedirect('ready', '/bills/123')]).toEqual(['/', '/', null]);
});
test('operator pages by session and role', () => {
  expect([opsStatus('loading', null), opsStatus('needsMfa', null), opsStatus('needsOnboarding', null), opsStatus('ready', 'OWNER_ADMIN'), opsStatus('ready', 'SUPER_ADMIN')]).toEqual(['loading', 'signedOut', 'notOperator', 'notOperator', 'ready']);
  expect([opsRedirect('signedOut', '/'), opsRedirect('notOperator', '/users'), opsRedirect('ready', '/login'), opsRedirect('ready', '/users')]).toEqual(['/login', '/not-operator', '/', null]);
});

test('every icon a screen names exists in the icon font', () => {
  const fs = require('fs'), path = require('path'), { iconName } = require('../src/ui/icons'), used = new Set<string>();
  // a lone word after icon / n, also inside a condition: icon="add", n={open ? 'a' : 'b'}, icon: 'x'
  const scan = (d: string) => fs.readdirSync(d, { withFileTypes: true }).forEach((e: any) => {
    const p = path.join(d, e.name);
    if (e.isDirectory()) return scan(p);
    if (!/\.tsx?$/.test(p)) return;
    for (const m of fs.readFileSync(p, 'utf8').matchAll(/\b(?:icon|n)(?:=|: ?)(?:"([a-z_0-9]+)"|\{([^}]*)\}|'([a-z_0-9]+)')/g)) {
      if (m[2] === undefined) used.add(m[1] ?? m[3]); else for (const q of m[2].matchAll(/[?:] '([a-z_0-9]+)'/g)) used.add(q[1]);
    }
  });
  scan(path.join(__dirname, '../src'));
  expect(used.size).toBeGreaterThan(60);
  expect([...used].filter((n) => !iconName(n))).toEqual([]);
});
