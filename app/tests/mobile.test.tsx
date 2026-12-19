// Port of mobile_app/test/rooms_one_app_test.dart (MOB-01): the role decides which app a person sees; nobody lands on the other one's pages.
import React from 'react';
import { AppSession } from '../src/core/session';
import { demo, resetDemo } from '../src/demo/server';
import { RoomsOneApp } from '../src/mobile/main';
import { act, newNav, screen, settle, show, signedIn, size } from './kit';

let s: AppSession;
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const apps = () => [screen.queryAllByTestId('tenantApp').length, screen.queryAllByTestId('ownerApp').length];
beforeEach(() => { resetDemo('owner'); size(390); });
async function open(residentLogin = false) { s = await signedIn(); await show(<RoomsOneApp s={s} nav={newNav()} residentLogin={residentLogin} />); await settle(); }
async function become(status: AppSession['status'], role: string | null = null) {
  await act(async () => { s.me = status === 'signedOut' ? null : ({ onboarded: !!role, role } as any); s.status = status; s.changed(); });
  await settle(3);
}

test('signed out: the shared login, Google or mobile number only', async () => {
  await open(); await become('signedOut');
  expect([has('Continue with Google'), has('Sign in with mobile number'), has(/FlatDesk/), has('Resident'), has('Operator')]).toEqual([true, true, false, true, false]);
});
test('a tenant gets the tenant app, and the login again after sign-out', async () => {
  await open(); await become('loading', 'RESIDENT');
  expect(apps()).toEqual([1, 0]);
  await become('signedOut');
  expect([apps(), has('Resident')]).toEqual([[0, 1], true]);
});
test('an owner gets the owner app', async () => {
  await open(); await become('loading', 'OWNER_ADMIN');
  expect(apps()).toEqual([0, 1]);
});
test.each([[true, [1, 0]], [false, [0, 1]]])('first sign-in, no role yet: Resident form (%s) decides', async (resident, want) => {
  demo.answers['/resident/join'] = new Response(JSON.stringify({ code: 'NO_INVITE', message: '' }), { status: 404 }); // else the sample joins at once
  await open(resident); await become('needsOnboarding');
  expect(apps()).toEqual(want);
});
test('the operator is sent to the operator website', async () => {
  await open(); await become('ready', 'SUPER_ADMIN');
  expect([has(/operator website/), apps()]).toEqual([true, [0, 0]]);
});
