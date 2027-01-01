// P1-UX-07: the Bills page says in plain words who has to pay, how much and for what; the money is taken right there.
import { fireEvent, screen, within } from '@testing-library/react-native';
import React from 'react';
import { demo, resetDemo } from '../src/demo/server';
import t from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { selectedProperty } from '../src/owner/ui';
import { openUrl } from '../src/device';
import { newNav, settle, show, signedIn, size, tap, tapText, texts, type } from './kit';

beforeEach(() => { resetDemo('owner'); selectedProperty.set(null); });
const nav = newNav('/invoices');
const open = async (w = 360) => { nav.go('/invoices'); size(w); await show(<OwnerApp s={await signedIn()} nav={nav} />); await settle(); };
const tapLabel = async (l: string) => { await fireEvent.press(screen.getAllByLabelText(l)[0]); await settle(); };
const shown = () => screen.queryAllByTestId(/^bill-/).map((n) => n.props.testID);
const count = (v: string) => within(screen.getByTestId('show-' + v)).getByText(/^\d+$/).props.children;

test('the unpaid bills come first, the oldest on top; the counts pick the list', async () => {
  await open();
  expect([count('open'), count('late'), count('paid')]).toEqual([2, 1, 2]);
  expect(shown()).toEqual(['bill-inv1', 'bill-inv0']);
  expect([texts(/^₹29,046 of ₹1,29,046 paid$/).length, screen.getAllByText('₹1,00,000').length]).toEqual([1, 1]);
  await tap('show-late'); expect(shown()).toEqual(['bill-inv1']);
  await tap('show-paid'); expect(shown()).toEqual(['bill-inv2', 'bill-inv4']);
  await tapText(t.billCancelled(1)); expect(shown()).toEqual(['bill-inv3']);
});
test.each([360, 1280])('money is taken in the list at %i px', async (w) => {
  await open(w); await tap('takeMoney-inv0');
  expect(screen.getByTestId('amount').props.value).toBe('100000.00');
  await tap('save');
  expect(demo.sent.find((x) => x.path === '/payments')!.body).toMatchObject({ invoiceId: 'inv0', amount: '100000.00' });
});
test('a tap opens the bill; search finds a flat or a name', async () => {
  await open(); await type('billSearch', 'nobody at all'); await settle();
  expect(shown()).toEqual([]);
  await type('billSearch', '301'); await settle(); expect(shown()).toHaveLength(2);
  await tap('bill-inv0'); expect(nav.path).toBe('/invoices/inv0');
});
test('a reminder before the last day is not called late', async () => {
  const b = demo.owner.invoices.find((i) => i.id === 'inv0')!; b.occupants = { name: 'Asha', phone: '+919876543210' };
  demo.owner.invoices = [b]; (openUrl as jest.Mock).mockClear();
  await open(); await tapLabel('Message on WhatsApp');
  const text = decodeURIComponent((openUrl as jest.Mock).mock.calls[0][0]);
  expect(text).toMatch(/Asha.*₹1,00,000/); expect(text).not.toMatch(/overdue/);
});
test('everything paid: good news, not an empty table', async () => {
  for (const i of demo.owner.invoices) i.status = 'PAID';
  await open(); expect(texts(new RegExp(t.billsAllPaid)).length).toBe(1);
});
test('another bill: flat, what for and amount; the quantity only when asked', async () => {
  await open(); await tapText(t.adhocInvoice);
  expect(screen.queryByTestId('qty0')).toBeNull();
  await tapText(t.mtrOptions); expect(screen.getByTestId('qty0').props.value).toBe('1');
});
