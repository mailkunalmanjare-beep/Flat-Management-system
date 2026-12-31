// P1-UX-03: green design. The daily jobs are one tap away: round buttons on Home, the + between the tabs, main buttons at the bottom.
import { act, fireEvent, screen, within } from '@testing-library/react-native';
import React from 'react';

import type { Nav } from '../src/core/nav';
import { resetDemo } from '../src/demo/server';
import t from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { counts } from '../src/owner/ui';
import { C } from '../src/ui/theme';
import { alerts, newNav, settle, show, signedIn, size, tapText } from './kit';

let nav: Nav;
async function open(path = '/', width = 360) { size(width); const s = await signedIn(); nav = newNav(path); await show(<OwnerApp s={s} nav={nav} />); await settle(); }
const press = async (id: string) => { await fireEvent.press(screen.getByTestId(id)); await settle(); };
const has = (x: string) => screen.queryAllByText(x).length > 0;
beforeEach(() => { resetDemo('owner'); counts.reset(); });

test('home: four round buttons open the daily jobs', async () => {
  for (const [i, path] of [['0', '/flats'], ['1', '/flats'], ['2', '/meters']]) { await open(); await press('quick-' + i); expect(nav.path.split('?')[0]).toBe(path); }
  await open(); await press('quick-0');
  expect(screen.getByTestId('show-due').props['aria-selected'] ?? screen.getByTestId('show-due').props.accessibilityState?.selected).toBe(true);
});
test('the + is on every phone page, and opens the form itself, once', async () => {
  await open('/flats'); await press('plus');
  expect(has(t.quickTitle)).toBe(true);
  await press('plus-3');
  expect([nav.path, alerts()]).toEqual(['/expenses', 0]);
  expect(screen.queryAllByText(t.addExpense).length).toBeGreaterThan(1); // the form's title and the page's button
  await tapText(t.cancel); await settle();
  expect([nav.full, screen.queryAllByText(t.addExpense).length]).toEqual(['/expenses', 1]); // closed, and a refresh will not open it again
  await act(async () => { nav.back(); }); await settle();
  expect(nav.path).toBe('/flats');
});
test.each([['plus-4', '/complaints', t.newComplaint], ['plus-5', '/notices', t.newNotice]])('%s opens its form', async (id, path, title) => {
  await open(); await press('plus'); await press(id);
  expect([nav.path, screen.queryAllByText(title).length > 1]).toEqual([path, true]);
});
test('main buttons sit at the bottom on phones; the computer has no +', async () => {
  await open('/flats');
  expect(within(screen.getByTestId('mainButtons')).queryAllByText(t.addFlats)).toHaveLength(1);
  await open('/flats', 1280);
  expect([screen.queryAllByTestId('mainButtons').length, screen.queryAllByTestId('plus').length]).toEqual([0, 0]);
});
test('words are easy to read on their colours (WCAG 4.5)', () => {
  const lum = (h: string) => { const v = [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255).map((x) => (x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4)); return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]; };
  const ratio = (a: string, b: string) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
  const pairs = [['#FFFFFF', C.primary], ['#FFFFFF', C.navy], [C.navy, C.gold], [C.navyMuted, C.navy], [C.navy, C.primaryMuted], [C.primaryDark, C.primarySoft], [C.success, C.successSoft], [C.info, C.infoSoft], [C.warning, C.warningSoft], [C.danger, C.dangerSoft], [C.success, C.goldSoft], [C.danger, C.goldSoft],
    ...[C.surface, C.frame, C.chip, C.primarySoft, C.infoSoft, C.peach].flatMap((bg) => [[C.textMuted, bg], [C.textSecondary, bg], [C.link, bg]])];
  expect(pairs.filter(([a, b]) => ratio(a, b) < 4.5)).toEqual([]);
});
