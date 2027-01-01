// P1-UX-02: one form style everywhere: a clear label above a large box, words for what to do, lists from the bottom on phones.
import React from 'react';
import { StyleSheet } from 'react-native';
import { iconOf } from '../src/ui/form';
import { resetDemo } from '../src/demo/server';
import { iconName } from '../src/ui/icons';
import { OwnerApp } from '../src/owner/app';
import { act, fireEvent, newNav, screen, settle, show, signedIn, size } from './kit';

const open = async (p: string, button: RegExp | string, w = 360) => { resetDemo('owner'); size(w); await show(<OwnerApp s={await signedIn()} nav={newNav(p)} />); await settle(); await act(async () => { fireEvent.press(screen.getAllByText(button)[0]); }); await settle(); };

test('boxes are large, with text a phone does not zoom into', async () => {
  await open('/properties', 'Add property');
  const s = StyleSheet.flatten(screen.getByTestId('name').props.style);
  expect(s.fontSize).toBeGreaterThanOrEqual(16); expect(s.minHeight).toBeGreaterThanOrEqual(50);
});
test('a wrong answer says so under its box', async () => {
  await open('/properties', 'Add property');
  await act(async () => { fireEvent.press(screen.getByTestId('save')); }); await settle();
  expect(screen.getAllByTestId('fieldError').length).toBe(1);
});
test('on a phone a list opens from the bottom with its question on top; a tap chooses', async () => {
  await open('/complaints', 'New complaint');
  await act(async () => { fireEvent.press(screen.getByTestId('category')); }); await settle();
  expect(screen.getByTestId('sheet')).toBeTruthy(); expect(screen.getByTestId('sheetTitle')).toHaveTextContent('Category');
  await act(async () => { fireEvent.press(screen.getAllByRole('menuitem')[1]); }); await settle();
  expect(screen.queryByTestId('sheet')).toBeNull(); expect(screen.getByTestId('category')).not.toHaveTextContent('Choose');
});
test('how it was paid is one tap', async () => {
  await open('/flats/flat31', 'Record payment');
  await act(async () => { fireEvent.press(screen.getByTestId('choice-CASH')); });
  expect(screen.getByTestId('choice-CASH').props['aria-checked'] ?? screen.getByTestId('choice-CASH').props.accessibilityState?.checked).toBe(true);
  expect(screen.queryByTestId('mode')).toBeNull();
});
test('icons come from what is asked and all exist', () => {
  expect(iconOf('name')).toBe('person_outline'); expect(iconOf('city')).toBe('place_outlined'); expect(iconOf('home_pincode')).toBe('place_outlined'); expect(iconOf('last4')).toBe('badge_outlined'); expect(iconOf('days')).toBe('event'); expect(iconOf('code')).toBeUndefined();
  for (const k of ['name', 'city', 'last4', 'password', 'email', 'reference', 'category', 'meter', 'note', 'property', 'flat', 'language', 'relation', 'occupation']) expect([k, !!iconName(iconOf(k)!)]).toEqual([k, true]);
});
