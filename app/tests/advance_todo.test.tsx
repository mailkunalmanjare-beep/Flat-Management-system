// P1-PAY-11 advance rent and P1-RPT-06 "To do today".
import React from 'react';
import { prefs } from '../src/core/prefs';
import { demo, resetDemo } from '../src/demo/server';
import { openUrl } from '../src/device';
import { lang } from '../src/core/lang';
import { OwnerApp } from '../src/owner/app';
import { reminded } from '../src/owner/todo';
import { counts } from '../src/owner/ui';
import { act, fireEvent, newNav, screen, settle, show, signedIn, size, tap, tapText, texts } from './kit';

let nav: ReturnType<typeof newNav>;
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const open = async (path: string, width = 360) => { size(width); nav = newNav(path); await show(<OwnerApp s={await signedIn()} nav={nav} />); await settle(); };
const amount = async (v: string) => { const all = screen.getAllByLabelText(/^Amount/); await fireEvent.changeText(all[all.length - 1], v); await settle(); };
const body = (path: string) => demo.sent.filter((x) => x.path === path).at(-1)?.body as any;
const dash = (over: object) => { demo.answers['rpc/dashboard_summary'] = { flats: 5, occupied: 5, properties: 1, collected: 0, billed: 0, pending: 0, overdue: 500, overdueFlats: 0, expenses: 0, openComplaints: {}, leasesEnding30: 0, byMonth: [], ...over }; };
beforeEach(async () => { resetDemo('owner'); counts.reset(); reminded.reset(); await prefs.set('reminded', null); (openUrl as jest.Mock).mockClear(); });
afterEach(() => lang.set('en'));

test('more than the bill: the owner sees that the extra is kept, and the tenant is told', async () => {
  await open('/invoices/inv0');
  const inv = demo.owner.invoices.find((i) => i.id === 'inv0')!, due = inv.total - inv.amount_paid;
  await tapText('Record payment');
  expect(screen.queryByTestId('advanceNote')).toBeNull();
  await amount(String(due + 20000));
  expect([has('₹20,000.00 kept as advance rent'), has('It pays the next bills by itself.')]).toEqual([true, true]);
  await tap('save');
  expect([body('/payments').advance, Number(body('/payments').amount)]).toEqual([true, due + 20000]);
  expect(has('₹20,000.00 kept as advance rent')).toBe(true);
  await tap('paidWhatsapp');
  const text = decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0]);
  expect(text).toContain('Advance rent kept: ₹20,000.00'); expect(text).toContain(inv.invoice_no); expect(text).not.toMatch(/undefined|NaN|Still to pay/);
});
test('an ordinary payment is sent as before', async () => {
  await open('/invoices/inv0');
  await tapText('Record payment'); await tap('save');
  expect('advance' in body('/payments')).toBe(false);
});
test('a bill without a tenant still refuses more than its amount', async () => {
  Object.assign(demo.owner.invoices.find((i) => i.id === 'inv0')!, { occupant_id: null, occupants: null });
  await open('/invoices/inv0');
  await tapText('Record payment'); await amount('99999999'); await tap('save');
  expect([body('/payments'), screen.queryByTestId('advanceNote')]).toEqual([undefined, null]);
});
test.each([360, 1280])('advance rent from the flat page: 3 months with one tap (%i px)', async (w) => {
  demo.answers.v_flat_balance = [{ flat_id: 'flat31', due: 10000 }];
  await open('/flats/flat31', w);
  await tapText('Take advance rent');
  expect(has('First ₹10,000.00 pays the unpaid bills. The rest is kept.')).toBe(true);
  await tap('months3');
  expect([has('₹3,75,000.00 kept as advance rent'), has('Enough for about 3 months of rent')]).toEqual([true, true]);
  await tap('save');
  expect(Number(body('/leases/lease1/advance-payments').amount)).toBe(385000);
  expect(screen.queryByTestId('paidWhatsapp')).not.toBeNull();
});
test.each([360, 1280])('the flat page shows what is kept; what an advance paid is not a second payment (%i px)', async (w) => {
  demo.answers.v_advance = [{ flat_id: 'flat31', left_amount: 25000 }, { flat_id: 'flat31', left_amount: 5000 }];
  demo.answers.payments = [
    { id: 'a', flat_id: 'flat31', type: 'ADVANCE', mode: 'CASH', amount: 40000, receipt_no: 'R-ADV', paid_at: '2026-12-01T00:00:00Z', invoice_id: null, reverses_payment_id: null },
    { id: 'u', flat_id: 'flat31', type: 'INVOICE', mode: 'ADVANCE', amount: 10123, receipt_no: null, paid_at: '2026-12-01T00:00:00Z', invoice_id: 'inv0', advance_id: 'a', reverses_payment_id: null }];
  await open('/flats/flat31', w);
  expect(has(/₹30,000/)).toBe(true);
  await tapText('Payments');
  expect([has('R-ADV'), has(/10,123/)]).toEqual([true, false]);
});

test('to do today: only what waits, payments to check first, each line opens its page', async () => {
  await open('/');
  const order = texts(/^(Check 1 payment|Remind 2 people|3 complaints are open|Read 2 light meters|1 lease ends soon)$/);
  expect(order).toEqual(['Check 1 payment', 'Remind 2 people', '3 complaints are open', 'Read 2 light meters', '1 lease ends soon']);
  await tapText('Check 1 payment');
  expect([nav.path, has(/UTR 412345678901/)]).toEqual(['/payments', true]);
  for (const [line, path] of [['Read 2 light meters', '/meters'], ['3 complaints are open', '/complaints'], ['1 lease ends soon', '/leases-ending']]) {
    await act(async () => nav.go('/')); await settle(); await tapText(line);
    expect(nav.path).toBe(path);
  }
});
test('it is on the computer too, and says when all is done', async () => {
  dash({ todo: { late: [], approve: 0, meters: 0 } });
  await open('/', 1280);
  expect([has('To do today'), has('All done for today')]).toEqual([true, true]);
});
test('a person who got a message leaves the list for today only', async () => {
  await open('/');
  await tapText('Remind 2 people'); await tapText('WhatsApp');
  expect(has('Reminded today')).toBe(true);
  await act(async () => nav.go('/')); await settle();
  expect([has('Remind 1 person'), has('1 person reminded today')]).toEqual([true, true]);
  expect(await prefs.get('reminded')).toMatch(/^\d{4}-\d\d-\d\d,flat31$/);
  reminded.reset(); await prefs.set('reminded', '2020-01-01,flat31,flat22'); await reminded.load();
  await act(async () => nav.go('/late')); await act(async () => nav.go('/')); await settle();
  expect(has('Remind 2 people')).toBe(true);
});
test.each(['hi', 'mr'] as const)('in %s, on a small phone with large letters', async (l) => {
  lang.set(l); size(320, 1.3); nav = newNav('/'); await show(<OwnerApp s={await signedIn()} nav={nav} />); await settle();
  expect([has('To do today'), has(l === 'hi' ? 'आज के काम' : 'आजची कामे')]).toEqual([false, true]);
});
