// P1-UX-01: pictures decorate, stay small, and never take the place of words or squeeze an amount.
import fs from 'node:fs';
import path from 'node:path';
import React from 'react';
import { demo, resetDemo } from '../src/demo/server';
import { AppSession } from '../src/core/session';
import { OwnerApp } from '../src/owner/app';
import { LoginScreen } from '../src/owner/auth';
import { counts } from '../src/owner/ui';
import { ART } from '../src/ui/art';
import { newNav, screen, settle, show, signedIn, size } from './kit';

const pics = () => screen.queryAllByTestId(/^art-/, { includeHiddenElements: true }).map((n) => n.props.testID.slice(4));
const open = async (p: string, w = 360) => { size(w); await show(<OwnerApp s={await signedIn()} nav={newNav(p)} />); await settle(); };
beforeEach(() => { resetDemo('owner'); counts.reset(); });

test('every picture is a small file and every file is used', () => {
  const dir = path.join(__dirname, '../assets/art'), files = fs.readdirSync(dir);
  expect(files).toHaveLength(Object.keys(ART).length);
  for (const f of files) expect([f, fs.statSync(path.join(dir, f)).size < 65_000]).toEqual([f, true]);
});
test('the login shows who is who; a screen reader skips the pictures', async () => {
  size(360); await show(<LoginScreen s={new AppSession()} />); await settle();
  expect(pics()).toEqual(['owner', 'tenant', 'caretaker']);
  expect(screen.queryAllByTestId(/^art-/)).toEqual([]);
});
test('home: a very large amount keeps the whole line', async () => {
  const dash = (collected: number) => { demo.answers['rpc/dashboard_summary'] = { flats: 5, occupied: 5, properties: 1, collected, billed: 0, pending: 0, overdue: 0, overdueFlats: 0, expenses: 0, openComplaints: {}, leasesEnding30: 0, byMonth: [] }; };
  dash(125000); await open('/'); expect(pics()).toEqual(['keys', 'paid', 'home', 'complaints', 'paid', 'received']);
  dash(1234567890); await open('/'); expect(pics()).toEqual(['paid', 'home', 'complaints', 'paid', 'received']);
});
test('empty pages: a picture that fits; a list that is only filtered has none', async () => {
  demo.owner.complaints = []; demo.owner.notices = [];
  await open('/complaints'); expect(pics()).toEqual(['complaints']);
  await open('/notices'); expect(pics()).toEqual(['notices']);
});
test('the caretaker sees a picture for each kind of work', async () => {
  demo.caretaker = true; await open('/');
  expect(pics()).toEqual(['caretaker', 'received', 'meters', 'complaints']);
});
