// P1-UX-04: adding an expense is mostly taps; the phone's page shows the month, where the money went and the days.
import { fireEvent, screen, within } from '@testing-library/react-native';
import React from 'react';
import { addDays, today } from '../src/core/format';
import { demo, resetDemo } from '../src/demo/server';
import t from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { counts, selectedProperty } from '../src/owner/ui';
import { newNav, settle, show, signedIn, size, tap, tapText, texts, type } from './kit';

const open = async (w = 360) => { size(w); await show(<OwnerApp s={await signedIn()} nav={newNav('/expenses')} />); await settle(); };
const sent = () => demo.sent.filter((x) => x.path.startsWith('/expenses') && x.method !== 'GET');
const EX = demo.owner.expenses[0], put = (list: object[]) => { demo.owner = { ...demo.owner, expenses: list.map((o) => ({ ...EX, bill_key: null, vendor_name: null, ...o })) }; };
const one = () => { demo.owner = { ...demo.owner, properties: demo.owner.properties.slice(0, 1) }; };
beforeEach(() => { resetDemo('owner'); counts.reset(); selectedProperty.id = null; });

test('amount and one tap are enough; the day is today', async () => {
  one(); await open(); await tapText(t.addExpense);
  await type('amount', '450'); await tap('category-WATER');
  expect(screen.getByTestId('save')).toHaveTextContent('Save ₹450');
  await tap('save');
  expect(sent().map((x) => [x.method, x.path, x.body])).toEqual([['POST', '/expenses', expect.objectContaining({ propertyId: demo.owner.properties[0].id, category: 'WATER', amount: '450', expenseDate: today() })]]);
  expect(screen.queryByTestId('amount')).toBeNull();
});
test('yesterday is one tap; what is missing is said under its question and nothing is sent', async () => {
  await open(); await tapText(t.addExpense); await tap('save');
  expect([screen.getAllByTestId('fieldError').length, sent().length]).toEqual([3, 0]); // amount, what for, property
  await type('amount', '99.50'); await tap('category-REPAIR'); await tap('choice-' + demo.owner.properties[1].id); await tap('day-yesterday');
  expect(screen.queryAllByTestId('fieldError')).toHaveLength(0);
  await tap('save');
  expect(sent()[0].body).toMatchObject({ amount: '99.50', propertyId: demo.owner.properties[1].id, expenseDate: addDays(today(), -1) });
});
test('phone: total, where it went, and the days; a kind filters the days, not the total', async () => {
  const d = today(); put([{ expense_date: d, amount: 1000, category: 'REPAIR' }, { id: 'w', category: 'WATER', amount: 250, expense_date: d }]);
  await open();
  expect(screen.getByTestId('spent')).toHaveTextContent('₹1,250');
  expect([texts(/^2 expenses$/).length, texts(/^Today$/).length]).toEqual([1, 1]);
  await tap('kind-WATER');
  expect([screen.queryAllByTestId('expense-w').length, screen.queryAllByTestId('expense-ex1').length]).toEqual([1, 0]);
  expect(screen.getByTestId('spent')).toHaveTextContent('₹1,250');
});
test('a tap on an expense opens it with its answers; it can be removed there after a question', async () => {
  put([{ expense_date: today() }]);
  await open(); await tap('expense-ex1');
  expect(screen.getByTestId('amount').props.value).toBe('148750.5');
  await tap('removeExpense');
  expect(sent()).toHaveLength(0);
  await tapText(t.remove);
  expect(sent().map((x) => [x.method, x.path])).toEqual([['DELETE', '/expenses/ex1']]);
  expect(screen.queryByTestId('amount')).toBeNull();
});
test('nothing spent: a friendly empty page; the computer keeps its table', async () => {
  put([]); await open();
  expect(texts(/No expenses in this month/)).toHaveLength(1);
  await open(1280);
  expect([screen.queryAllByTestId('spent').length, texts(/^Total$/).length]).toEqual([0, 1]);
});
