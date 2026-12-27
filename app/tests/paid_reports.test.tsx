// P1-PAY-10: after a payment, tell the tenant on WhatsApp. P1-RPT-05: reports as pictures.
import React from 'react';
import { demo, resetDemo } from '../src/demo/server';
import { openUrl } from '../src/device';
import { lang } from '../src/core/lang';
import t from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { ProofCards } from '../src/owner/proofs';
import { byFlat, sums } from '../src/owner/reports';
import { counts } from '../src/owner/ui';
import { alerts, newNav, screen, settle, show, signedIn, size, tap, tapText } from './kit';

const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const link = () => { const u = (openUrl as jest.Mock).mock.calls.at(-1)?.[0] as string; return [u.split('?')[0], decodeURIComponent(u.split('text=')[1])]; };
const open = async (path: string, width = 360) => { size(width); await show(<OwnerApp s={await signedIn()} nav={newNav(path)} />); await settle(); };
beforeEach(() => { resetDemo('owner'); counts.reset(); (openUrl as jest.Mock).mockClear(); });
afterEach(() => lang.set('en'));

test('after a payment the owner can send the receipt on WhatsApp', async () => {
  demo.answers['POST /payments'] = { id: 'p9', receiptNo: 'RCP/2026-27/0009', amount: 100 };
  await open('/invoices/inv0');
  const inv = demo.owner.invoices.find((i) => i.id === 'inv0')!;
  await tapText(t.recordPayment); await tap('save');
  expect(has(t.sendOnWhatsapp)).toBe(true);
  expect(openUrl).not.toHaveBeenCalled(); // only when the owner taps
  await tap('paidWhatsapp');
  const [to, text] = link();
  expect(to).toBe('https://wa.me/' + inv.occupants.phone.replace('+', ''));
  expect(text).toContain('RCP/2026-27/0009'); expect(text).toContain(inv.invoice_no); expect(text).toContain('₹100.00'); expect(text).toContain('Still to pay: ₹99,900.00');
});
test('a bill paid in full says so, in the language of the tenant', async () => {
  demo.owner.org_settings[0].message_language = 'hi';
  await open('/invoices/inv0');
  await tapText(t.recordPayment); await tap('save');
  expect(has(t.nothingLeft)).toBe(true);
  await tap('paidWhatsapp');
  expect(link()[1]).toContain('कुछ बाकी नहीं');
});
test('nothing pops up when the payment is not saved', async () => {
  demo.answers['POST /payments'] = new Response(JSON.stringify({ code: 'X', message: 'No' }), { status: 409 });
  await open('/invoices/inv0');
  await tapText(t.recordPayment); await tap('save');
  expect(screen.queryByTestId('paidWhatsapp')).toBeNull();
});
test('an approved screenshot offers WhatsApp too; without a number only the receipt', async () => {
  demo.answers['POST /payment-proofs/p1/approve'] = { id: 'p9', receiptNo: 'RCP/9', amount: 500 };
  const proof = { id: 'p1', amount: 500, utr: '123456789012', file_key: 'x', created_at: '2026-12-08T10:00:00Z', occupants: { name: 'ganesh', phone: '+919876543210' }, flats: { number: '101' }, invoices: { invoice_no: 'INV-1' } };
  await signedIn();
  await show(<ProofCards rows={[proof]} onDone={() => {}} />);
  await tap('approveProof-p1'); await tap('confirm'); await tap('paidWhatsapp');
  expect(link()[0]).toBe('https://wa.me/919876543210');
  await show(<ProofCards rows={[{ ...proof, occupants: { name: 'ganesh', phone: null } }]} onDone={() => {}} />);
  await tap('approveProof-p1'); await tap('confirm');
  expect([screen.queryByTestId('paidWhatsapp'), has(t.receiptPdf)]).toEqual([null, true]);
});

const R: Record<string, unknown> = {
  'income-expense': { columns: ['Month', 'Collected', 'Expenses', 'Net'], moneyColumns: [1, 2, 3], rows: [['2026-11', 40000, 5000, 35000], ['2026-12', 30000, 10000, 20000]] },
  expenses: { columns: ['Category', 'Entries', 'Amount'], moneyColumns: [2], rows: [['REPAIR', 2, 12000], ['WATER', 1, 3000]] },
  collection: { columns: ['Date', 'Receipt', 'Flat', 'Paid by', 'Mode', 'Amount'], moneyColumns: [5], rows: [['2026-12-02', 'R1', '101', 'Asha', 'UPI', 50000], ['2026-12-03', 'R2', '102', 'Ravi', 'CASH', 25000], ['2026-12-03', null, '102', 'Ravi', 'CASH', -5000]] },
  dues: { columns: ['Flat', 'Occupant', 'Phone', 'Invoice', 'Due date', 'Days late', 'Balance'], moneyColumns: [6], rows: [['101', 'Asha', null, 'I1', '2026-12-05', 5, 1000], ['102', 'Ravi', null, 'I2', '2026-11-05', 35, 7000], ['101', 'Asha', null, 'I3', '2026-12-09', 1, 500]] },
  ledger: { columns: ['Date', 'Entry', 'Reference', 'Charged', 'Paid', 'Balance'], moneyColumns: [3, 4, 5], rows: [['2026-12-01', 'Invoice', 'I1', 9000, 0, 9000], ['2026-12-02', 'Payment · UPI', 'R1', 0, 4000, 5000]] },
};
test('sums: per kind, largest first, reversed payments taken off, nothing below zero', () => {
  expect(sums((R.collection as any).rows, 4, 5)).toEqual([['UPI', 50000], ['CASH', 20000]]);
  expect(sums([['UPI', 5], ['UPI', -5]], 0, 1)).toEqual([]);
  expect(byFlat((R.dues as any).rows)).toEqual([['102 · Ravi', 7000], ['101 · Asha', 1500]]);
});
describe.each([320, 1280])('reports at %i px', (width) => {
  beforeEach(() => { for (const k in R) demo.answers['/reports/' + k] = R[k]; });
  test('the overview shows all the money in pictures', async () => {
    await open('/reports', width);
    for (const x of ['₹70,000', '₹15,000', '₹55,000', '₹8,500', t.whoHasToPay, '102 · Ravi', t.spentOnWhat, t.howTheyPaid]) expect([x, has(x)]).toEqual([x, true]);
    expect(has(/₹20,000/)).toBe(true); // December, the newest month, is picked
    await tap('month-2026-11');
    expect(has(/₹35,000/)).toBe(true);
    expect(alerts()).toBe(0);
  });
  test('See all keeps the months of the overview', async () => {
    await open('/reports', width);
    await tap('period-12');
    await tapText(t.seeAll); // the last one: how they paid
    const d = new Date(), from = new Date(d.getFullYear(), d.getMonth() - 11, 1);
    expect([has(t.allEntries), has(new RegExp(`^01 .* ${from.getFullYear()}$`)) || screen.queryAllByDisplayValue(new RegExp(String(from.getFullYear()))).length > 0]).toEqual([true, true]);
  });
  test('every report starts with its picture, then the entries', async () => {
    await open('/reports?r=dues', width);
    expect([has('102 · Ravi'), has('I3')]).toEqual([true, true]);
    await tapText(t.reportName('expenses'));
    expect([has('₹12,000'), has(t.allEntries)]).toEqual([true, true]);
  });
  test('a new owner without any money sees a friendly page', async () => {
    for (const k in R) demo.answers['/reports/' + k] = { ...(R[k] as object), rows: k === 'income-expense' ? [['2026-12', 0, 0, 0]] : [] };
    await open('/reports', width);
    expect([has(t.nobodyOwes), alerts()]).toEqual([true, 0]);
  });
});
