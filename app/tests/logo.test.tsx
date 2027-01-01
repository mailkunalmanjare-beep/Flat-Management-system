// P1-UX-05: the app's own logo is on every login page and in the computer menu; an owner's own logo takes its place in the menu.
import { screen } from '@testing-library/react-native';
import React from 'react';
import { resetDemo } from '../src/demo/server';
import { OwnerApp } from '../src/owner/app';
import { AuthLayout } from '../src/ui/auth';
import { newNav, settle, show, signedIn, size } from './kit';

beforeEach(() => resetDemo());
const logos = () => [screen.queryAllByTestId('appLogo', { includeHiddenElements: true }).length, screen.queryAllByTestId('brandLogo', { includeHiddenElements: true }).length];
test.each([360, 1280])('login page at %i px', async (w) => {
  size(w); await show(<AuthLayout tagline="x">{null}</AuthLayout>);
  expect(logos()).toEqual([1, 0]);
});
test('menu on a computer', async () => {
  size(1280); const s = await signedIn();
  await show(<OwnerApp s={s} nav={newNav('/expenses')} />); await settle();
  expect(logos()).toEqual([1, 0]);
  s.me = { ...s.me!, organization: { ...s.me!.organization!, logoUrl: 'https://example.com/a.png' } };
  await show(<OwnerApp s={s} nav={newNav('/expenses')} />); await settle();
  expect(logos()).toEqual([0, 1]);
});
