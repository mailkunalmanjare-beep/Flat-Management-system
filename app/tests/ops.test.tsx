// Ports of ops_web/test/{ops,agreement}_test.dart.
import React from 'react';
import { View } from 'react-native';
import { config } from '../src/core/config';
import type { Nav } from '../src/core/nav';
import { opsRedirect, opsStatus } from '../src/core/redirects';
import { AppSession, db } from '../src/core/session';
import { demo, resetDemo } from '../src/demo/server';
import t from '../src/l10n/ops';
import { OpsApp } from '../src/ops/app';
import { announcementBody, InviteDialog, inviteMessage } from '../src/ops/platform';
import { openDialog } from '../src/ui/overlay';
import { act, alerts, fireEvent, texts, newNav, screen, settle, show, signedIn, size, tap, tapText, type } from './kit';

let nav: Nav;
async function open(path = '/', width = 1400, scale = 1) { size(width, scale); const s = await signedIn(); nav = newNav(path); await show(<OpsApp s={s} nav={nav} />); await settle(); }
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const sent = () => demo.sent.map((x) => [x.method, x.path, x.body]);
beforeEach(() => { resetDemo('ops'); size(1400); });

test('only a SUPER_ADMIN gets in, with the password alone', () => {
  expect([opsStatus('ready', 'OWNER_ADMIN'), opsStatus('needsOnboarding', null), opsStatus('ready', 'SUPER_ADMIN')]).toEqual(['notOperator', 'notOperator', 'ready']);
  expect([opsRedirect('notOperator', '/'), opsRedirect('signedOut', '/organizations/x'), opsRedirect('ready', '/login'), opsRedirect('ready', '/users')]).toEqual(['/not-operator', '/login', '/', null]);
});
test.each([[360, 1.3], [800, 1], [1400, 1]])('every page opens at %i px', async (w, scale) => {
  await open('/', w, scale);
  for (const p of ['/', '/organizations', '/organizations/o1', '/owner-invites', '/agreements', '/agreements/a1', '/police', '/police/p1', '/users', '/announcements', '/plans', '/jobs']) {
    await act(async () => nav.go(p)); await settle();
    expect([p, nav.full, screen.queryAllByTestId('spinner').length, alerts()]).toEqual([p, p, 0, 0]);
    expect([p, texts(/undefined|NaN|\[object/)]).toEqual([p, []]);
  }
});
test('an owner sees that this site is for operators', async () => {
  demo.answers['/me'] = { onboarded: true, role: 'OWNER_ADMIN', name: 'Asha' };
  await open();
  expect([nav.path, has(t.notOperatorTitle)]).toEqual(['/not-operator', true]);
});
test('sign-in: only a password is asked, the login behind it is fixed; a refusal is shown', async () => {
  demo.signedIn = false; await db.auth.signOut();
  nav = newNav(); await show(<OpsApp s={new AppSession()} nav={nav} />); await settle();
  expect([nav.path, has(/Google/)]).toEqual(['/login', false]);
  await tap('signIn');
  expect([has(t.required), screen.queryByTestId('email'), has(t.email)]).toEqual([true, null, false]);
  const signIn = jest.spyOn(db.auth, 'signInWithPassword');
  await type('password', 'wrong'); await tap('signIn');
  expect([signIn.mock.calls[0][0], alerts()]).toEqual([{ email: config.operatorLogin, password: 'wrong' }, 1]);
  signIn.mockRestore();
});
test('dashboard shows the totals', async () => {
  demo.answers['/ops/dashboard'] = { organizations: 6, suspended: 1, byPlan: { PRO: 6 }, flats: 42, tenants: 30, residentLogins: 4, collectedThisMonth: 125000, newOrganizations: [{ month: '2026-12', count: 6 }], expiringSoon: [], failedJobs: 0 };
  await open();
  expect([has('6'), has('42'), has('1 suspended'), has('No failed jobs'), has('₹1,25,000')]).toEqual([true, true, true, true, true]);
});
test('disabling a login needs a reason, which is sent', async () => {
  demo.answers['/ops/users'] = [{ id: 'u1', role: 'RESIDENT', phone: '+919347221212', orgName: 'Sunrise', orgId: 'o1', active: true, removed: false, createdAt: '2026-12-08T10:00:00Z' }];
  await open('/users');
  await type('userSearch', '9347'); await tapText(t.search);
  expect(has('Resident · Resident')).toBe(true); // a resident shows no name
  await tap('disable-u1'); await tap('save');
  expect(sent()).toEqual([]);
  await type('reason', 'Lost phone'); await tap('save');
  expect(sent()).toEqual([['POST', '/ops/users/u1/disable', { reason: 'Lost phone' }]]);
});
test('suspending an organization and changing its plan', async () => {
  await open('/organizations/o1');
  await tap('orgStatus'); await type('reason', 'Unpaid'); await tap('save');
  expect(sent()[0]).toEqual(['PUT', '/ops/organizations/o1/status', { status: 'SUSPENDED', reason: 'Unpaid' }]);
  await tap('changePlan'); await tap('save');
  expect(sent()[1]).toEqual(['PUT', '/ops/organizations/o1/plan', { planCode: 'PRO', validTill: '2027-03-31' }]);
});
test('P1-OPS-09: the copy-paste invite message', () => {
  const m = inviteMessage({ name: 'Asha', email: 'asha@test.local', phone: '+919876543210' });
  expect(m).toContain('https://'); expect(m).toContain('asha@test.local / +919876543210');
});
test('P1-OPS-09: an invite needs an email or a mobile', async () => {
  await show(<View />);
  void openDialog((close) => <InviteDialog plans={[{ code: 'FREE', name: 'Free' }]} close={close} />); await settle();
  await type('inviteName', 'Asha'); await tap('save');
  expect([has(t.emailOrMobile), sent()]).toEqual([true, []]);
  await type('invitePhone', '98765 43210'); await tap('save');
  expect(sent()).toEqual([['POST', '/ops/owner-invites', { name: 'Asha', email: null, phone: '+919876543210', planCode: 'FREE', validTill: null }]]);
});
test('an announcement opens that morning and closes that night; untouched dates keep their time', () => {
  const b = announcementBody({ message: ' Hi ', plan: null, starts: '2026-12-20', ends: '2026-12-27' });
  expect([b.message, new Date(b.startsAt).getHours(), new Date(b.endsAt).getHours()]).toEqual(['Hi', 0, 23]);
  const old = { startsAt: '2026-12-20T06:30:00.000Z', endsAt: '2026-12-27T06:30:00.000Z' };
  expect(announcementBody({ message: 'Hi', plan: null, starts: '2026-12-20', ends: '2026-12-27' }, old)).toMatchObject(old);
});
test('P1-OPS-10: a police application is rejected only with a reason', async () => {
  await open('/police/p1');
  expect(has('Asha Patil · Sunrise · 101')).toBe(true);
  await tap('rejectPolice'); await tap('save');
  expect(sent()).toEqual([]);
  await type('reason', 'Photo is blurry'); await tap('save');
  expect(sent()).toEqual([['POST', '/ops/police-verifications/p1/reject', { reason: 'Photo is blurry' }]]);
});
test('P1-OPS-10: approving uploads the certificate first', async () => {
  demo.answers['/ops/police-verifications/p1/certificate-url'] = { url: 'https://files.test/upload', key: 'cert' };
  await open('/police/p1');
  await tap('approvePolice');
  expect(sent()).toEqual([]); // asks first
  await tap('confirm');
  expect(sent().map((x) => x[1])).toEqual(['/ops/police-verifications/p1/certificate-url', '/ops/police-verifications/p1/approve']);
  expect(demo.sent[1].body).toEqual({ certificateKey: 'cert' });
});
test('P1-OPS-11: a rejection needs a reason and who must fix it', async () => {
  await open('/agreements/a1');
  expect([has('Asha Patil · Sunrise · 101'), has('₹15,000'), has('Index II')]).toEqual([true, true, true]);
  expect(screen.queryByTestId('inProcess')).toBeNull(); // already in process
  await tap('rejectAgreement'); await type('reason', 'PAN is blurry'); await fireEvent.press(screen.getByTestId('save')); await settle();
  expect(sent()).toEqual([]);
  await tap('fix-TENANT'); await tap('save');
  expect(sent()).toEqual([['POST', '/ops/rent-agreements/a1/reject', { reason: 'PAN is blurry', fixBy: 'TENANT' }]]);
});
