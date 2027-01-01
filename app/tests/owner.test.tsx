// Ports of admin_web/test/* and mobile_app/test/owner_screens_test.dart.
import React from 'react';
import { View } from 'react-native';
import type { Rec } from '../src/core/money';
import type { Nav } from '../src/core/nav';
import { AppSession, db } from '../src/core/session';
import { demo, resetDemo } from '../src/demo/server';
import { openUrl } from '../src/device';
import t from '../src/l10n/owner';
import { AgreementTable } from '../src/owner/agreement';
import { ApplyForm } from '../src/owner/agreement_apply';
import { OwnerApp } from '../src/owner/app';
import { LoginScreen } from '../src/owner/auth';
import { AddFlats, numberingOf, planFlats } from '../src/owner/add_flats';
import { BuildingView, type Flat } from '../src/owner/building';
import { KycReviewCard } from '../src/owner/kyc';
import { OccupantRow } from '../src/owner/money';
import { firstBillDue, showInvited, tenantForm } from '../src/owner/occupant_dialogs';
import { OnboardingScreen } from '../src/owner/onboarding';
import { ownerSave, sampleOwner } from '../src/demo/owner';
import { PoliceTable } from '../src/owner/police';
import { people } from '../src/owner/register';
import { AiCheck, ProofCards } from '../src/owner/proofs';
import { counts, OwnerCtx, parentOf } from '../src/owner/ui';
import { openDialog } from '../src/ui/overlay';
import { within } from '@testing-library/react-native';
import { act, alerts, fireEvent, texts, newNav, screen, settle, show, signedIn, size, tap, tapText, type } from './kit';

const PATHS = ['/', '/late', '/leases-ending', '/collection', '/flats', '/properties', '/properties/prop1', '/flats/flat31', '/flats/flat34', '/invoices', '/invoices/inv0', '/invoices/inv3', '/payments',
  '/complaints', '/complaints/c1', '/complaints/c2', '/more', '/occupants', '/occupants/occ0', '/occupants/occ3', '/residents', '/meters', '/notices',
  '/expenses', '/reports', '/police', '/agreements', '/agreements/owner', '/agreements/apply?flat=flat31', '/settings', '/security'];
/** What to tap on a page, in order, and a text that must be there afterwards. */
const TAPS: [path: string, taps: string[], then: string | RegExp][] = [
  ['/properties', [t.addProperty], t.propertyName], ['/properties/prop1', [t.addFlats], 'Add another wing or block'], ['/flats/flat31', ['Lease'], t.moveOut], ['/flats/flat31', ['Charges'], 'Add charge'], ['/flats/flat31', ['Invoices'], 'INV/2026/0040'],
  ['/flats/flat31', ['Payments'], 'RCT/2026/0030'], ['/flats/flat31', ['Complaints'], 'Kitchen sink is leaking and the cabinet below is wet'], ['/flats/flat31', ['Edit flat'], 'Flat number'], ['/flats/flat31', ['Charges', 'Add charge'], t.chargeType],
  ['/flats/flat31', ['Lease', 'Add tenant'], t.fullName], ['/flats/flat31', ['Lease', 'Move out'], t.moveOut], ['/flats/flat34', ['Add lease'], /^(Monthly rent \*?|Monthly rent|Who is the tenant\?)$/], ['/occupants', ['Add tenant'], /^(Flat|Which flat\?)$/],
  ['/invoices', ['Generate now'], t.month], ['/invoices', ['Ad hoc invoice'], 'Flat'], ['/invoices/inv0', ['Record payment'], 'Amount'], ['/payments', ['To approve (2)'], /UTR 412345678901/], ['/complaints', ['New complaint'], 'Title'],
  ['/residents', ['Invite tenant'], /^(Flat|Which flat\?)$/], ['/residents', ['Lease requests'], 'We would like to stay one more year with the same rent.'], ['/notices', ['New notice'], 'Title'], ['/notices', ['Messages log'], '+919822010001'],
  ['/expenses', ['Add expense'], 'How much did you spend?'], ['/police', ['Priyanka Raghunathan Deshmukh'], /Haveli/], ['/agreements', ['Priyanka Raghunathan Deshmukh'], 'Ramesh Chandrakant Patil'], ['/settings', ['Billing rules'], t.dueDay], ['/settings', ['Subscription'], 'Professional'], ['/settings', ['Audit log'], 'Invoice'],
];
let nav: Nav, s: AppSession;
async function open(path = '/', width = 360, scale = 1) {
  size(width, scale);
  s = await signedIn();
  nav = newNav(path);
  await show(<OwnerApp s={s} nav={nav} />);
  await settle();
  expect(s.status).toBe('ready');
}
const go = async (path: string) => { await act(async () => nav.go(path)); await settle(); };
const label = async (l: string) => { const all = screen.getAllByLabelText(l); await fireEvent.press(all[all.length - 1]); await settle(); };
const sent = () => demo.sent.map((x) => x.path.split('?')[0]);
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0 || screen.queryAllByLabelText(x).length > 0;
beforeEach(() => { resetDemo('owner'); counts.reset(); size(1280); });

describe.each([[320, 1.3], [360, 1], [600, 1], [1280, 1], [1500, 1.3]])('at %i px, text x%f', (width, scale) => {
  test('every screen opens', async () => {
    await open('/', width, scale);
    for (const path of PATHS) {
      await go(path);
      expect([path, nav.full]).toEqual([path, path]);
      expect([path, screen.queryAllByTestId('spinner').length, alerts()]).toEqual([path, 0, 0]);
      expect([path, texts(/undefined|NaN|\[object/)]).toEqual([path, []]);
    }
  });
  test('tabs and forms open', async () => {
    const bad: unknown[] = [];
    for (const [path, taps, then] of TAPS) {
      await open(path, width, scale);
      for (const x of taps) await tapText(width < 700 ? ({ 'Add lease': 'Add rent', Invoices: t.billsRowHelp } as Rec)[x] ?? x : x);
      if (!has(then) && !(typeof then === 'string' && has(then + ' *'))) bad.push([path, taps, then]);
    }
    expect(bad).toEqual([]);
  });
});

describe('phone home', () => {
  test('rent first, in plain words', async () => {
    await open('/', 360);
    for (const x of ['Hello, Ramesh', 'Rent received', '₹12,76,546', 'Still to come', '₹2,68,654', 'Remind 2 people', '₹1,47,546 is late', 'Empty rooms', 'Money spent', '₹1,60,751', 'Left with you', '₹11,15,796']) expect([x, has(x)]).toEqual([x, true]);
    expect([has('Top overdue flats'), has('Occupancy')]).toEqual([false, false]);
  });
  test('the computer keeps its page', async () => {
    await open('/', 1280);
    expect([has('Top overdue flats'), has('Rent received')]).toEqual([true, false]);
  });
  test('late rent: every late person with Call and WhatsApp when a number is known', async () => {
    await open('/', 360);
    await tapText('Remind 2 people');
    expect(nav.path).toBe('/late');
    await go('/late'); // a website opens every page as the first one: the arrow must still be there
    await label('Back');
    expect(nav.path).toBe('/');
    await tapText('Remind 2 people');
    expect(texts(/days late$/)).toEqual(['37 days late', '4 days late']);
    expect([has('₹1,29,046'), has('₹18,500'), has('No mobile number')]).toEqual([true, true, true]);
    expect([screen.queryAllByText('Call').length, screen.queryAllByText('WhatsApp').length]).toEqual([1, 1]);
    await tapText('Priyanka Raghunathan Deshmukh');
    expect(nav.path).toBe('/flats/flat31');
    await act(async () => { nav.back(); }); await act(async () => { nav.back(); }); await settle();
    expect(nav.path).toBe('/');
  });
  test('leases ending and the last 6 months open their own page', async () => {
    await open('/', 360);
    await tapText('Leases ending soon');
    expect([nav.path, has('In the next 30 days'), has('12 days left')]).toEqual(['/leases-ending', true, true]);
    await act(async () => { nav.back(); }); await settle();
    await tapText('Last 6 months');
    expect([nav.path, has('Total bills'), has('₹15,45,200')]).toEqual(['/collection', true, true]);
  });
  test('nobody late, nothing billed, more spent than came in', async () => {
    demo.answers['rpc/dashboard_summary'] = { flats: 2, occupied: 0, properties: 1, collected: 0, billed: 0, pending: 0, overdue: 0, overdueFlats: 0, expenses: 500, openComplaints: {}, leasesEnding30: 0, byMonth: [] };
    await open('/', 360);
    expect([has('All done for today'), has('-₹500') || has('−₹500'), texts(/NaN|Infinity/).length]).toEqual([true, true, 0]);
  });
  test('a new owner without flats is sent to add a property', async () => {
    demo.answers['rpc/dashboard_summary'] = { flats: 0, occupied: 0, properties: 0, collected: 0, billed: 0, pending: 0, overdue: 0, overdueFlats: 0, expenses: 0, openComplaints: {}, leasesEnding30: 0, byMonth: [] };
    await open('/', 360);
    expect([has(t.homeNext), has('Rent received')]).toEqual([true, false]);
  });
});

describe('phone: flats and tenants made easy', () => {
  test('flats: how many are full, empty and unpaid; one line each; the computer keeps its table', async () => {
    await open('/flats', 360);
    expect([has('Full'), has('Empty'), has('To pay')]).toEqual([true, true, true]);
    expect([has(/Area|Occupied/), has('₹2,29,092 to pay')]).toEqual([false, true]);
    await tap('show-empty');
    expect([has('₹2,29,092 to pay'), screen.queryAllByText('Add tenant').length > 0]).toEqual([false, true]);
    await tap('show-due');
    expect([has('₹2,29,092 to pay'), has('Add tenant')]).toEqual([true, false]);
  });
  test('an empty flat → Add tenant → who, rent, check: saved in one go', async () => {
    demo.answers['/occupants/onboard'] = { id: 'x', occupantId: 'new1' };
    await open('/flats', 360);
    await tap('show-empty'); await tapText('Add tenant');
    expect([has('Who will live here?'), has('Step 1 of 5')]).toEqual([true, true]);
    await tap('house-FAMILY');
    expect([has('Who is the tenant?'), has('Step 2 of 5'), screen.queryByTestId('rent')]).toEqual([true, true, null]);
    await tapText('Next');
    expect(has('Who is the tenant?')).toBe(true); // name and mobile are needed first
    await type('name', 'Asha Patil'); await type('phone', '9876543210'); await tapText('Next');
    expect(has('Who else is in the family?')).toBe(true); await tapText('Next'); // nobody has to be added
    expect([has('How much is the rent?'), screen.queryByTestId('grace')]).toEqual([true, null]);
    await tapText('Next');
    expect(has('How much is the rent?')).toBe(true);
    await type('rent', '15000'); await type('meter', '120'); await tapText('Next');
    expect([has('Is everything right?'), has('Asha Patil'), has('₹15,000')]).toEqual([true, true, true]);
    await tapText('Back');
    expect(screen.getByTestId('rent').props.value).toBe('15000');
    await tapText('Next'); expect(sent()).toEqual([]);
    await tap('done');
    expect(sent()).toEqual(['/invites/check', '/occupants/onboard', '/occupants/new1/invite']);
    expect(demo.sent[1].body).toMatchObject({ name: 'Asha Patil', phone: '+919876543210', monthlyRent: 15000, depositAmount: 0, meterReading: '120' });
  });
  test('a tenant without rent: the same easy steps, name filled in, only the lease is new', async () => {
    const o = demo.owner.occupants.find((x) => x.flat_id === 'flat34')!;
    await open('/flats/flat34', 360);
    await tapText('Add rent');
    expect([has('Who is the tenant?'), screen.getByTestId('name').props.value]).toEqual([true, o.name]);
    if (!o.phone) await type('phone', '9876543210');
    await tapText('Next'); await type('rent', '9000'); await tapText('Next'); await tap('done');
    expect(demo.sent.find((x) => x.path === '/leases')!.body).toMatchObject({ flatId: 'flat34', occupantId: o.id, monthlyRent: 9000 });
    expect(sent()).not.toContain('/occupants/onboard');
  });
  test('from Occupants the flat is asked first: one tap chooses it', async () => {
    await open('/occupants', 360);
    await tapText('Add tenant');
    expect([has('Which flat?'), has('Step 1 of 6')]).toEqual([true, true]);
    await fireEvent.press(screen.getAllByTestId(/^pick-/)[0]); await settle();
    expect(has('Who is the tenant?')).toBe(true);
  });
  test('a flat: who lives there and what is unpaid first, the rest behind plain rows', async () => {
    await open('/flats/flat31', 360);
    expect([has('Call'), has('WhatsApp'), has('₹2,29,092'), has('Area (sq ft)')]).toEqual([true, true, true, false]);
    await tapText('Payments');
    expect([has('RCT/2026/0030'), has('Call')]).toEqual([true, false]);
    await tapText('Back to flat 301');
    expect(has('Call')).toBe(true);
  });
  test('add flats: one question at a time, ready answers, then the building', async () => {
    let made: Rec | undefined;
    await act(async () => size(360)); await show(<View />);
    void openDialog((close) => <AddFlats title="Add flats" mode="new" had={[]} wings={[]} planRoom={async () => ({ used: 0, max: null })} save={async (b) => { made = b; }} close={close} />);
    await settle();
    expect([has('How many floors?'), has('What type are they?')]).toEqual([true, false]);
    await type('floors', '2'); await tapText('Next');
    await label('More: Flats on each floor'); await tapText('Single room'); await tapText('Next');
    await tapText('One letter'); await type('letter', 's'); await tapText('Next');
    expect([has('S101'), has('S203')]).toEqual([true, true]);
    await tapText('Create 6 flats');
    expect(made!.flats.map((f: Rec) => f.number)).toEqual(['S101', 'S102', 'S103', 'S201', 'S202', 'S203']);
  });
  test('a new property asks for the name; the rest only when wanted', async () => {
    await open('/properties', 360);
    await tapText(t.addProperty);
    expect([!!screen.queryByTestId('name'), screen.queryByTestId('pincode')]).toEqual([true, null]);
    await tapText('More details');
    expect(screen.queryByTestId('pincode')).toBeTruthy();
  });
});

test('where back goes', () => {
  expect(['/', '/payments', '/late', '/leases-ending', '/collection', '/flats/x', '/occupants/x', '/occupants', '/agreements/apply'].map(parentOf)).toEqual([null, '/', '/', '/', '/', '/flats', '/occupants', '/more', '/agreements']);
});
test('back: an opened page closes, a page goes to its list, a tab goes Home, Home leaves the app', async () => {
  await open();
  const back = async () => { let r = true; await act(async () => { r = nav.back(); }); await settle(); return r; };
  await tapText('Remind 2 people'); await tapText('Priyanka Raghunathan Deshmukh');
  expect(nav.path).toBe('/flats/flat31');
  await back(); expect(nav.path).toBe('/late');
  await back(); expect(nav.path).toBe('/');
  await tapText('More'); await tapText('Expenses');
  expect(nav.path).toBe('/expenses');
  await back(); expect(nav.path).toBe('/more');
  await go('/occupants/occ0');
  await back(); expect(nav.path).toBe('/occupants');
  await back(); await back(); expect(nav.path).toBe('/');
  expect(await back()).toBe(false);
});
test('no internet: the tabs stay, a plain message and Try again', async () => {
  await open();
  demo.fail = true;
  await go('/invoices/inv4');
  // Supabase tries 3 more times first (about 7 s), so wait by the clock: a timer of 1 ms takes 15 ms on Windows and 1 ms on Linux
  for (const end = Date.now() + 20000; Date.now() < end && !has('Try again');) await settle(100);
  expect(has('Try again')).toBe(true);
  expect(has('Flats')).toBe(true);
  demo.fail = false;
  await tapText('Try again');
  expect(has('INV/2026/0036')).toBe(true);
}, 30000);
test('a notice can be spoken and sent as a voice message only; an expense note can be spoken', async () => {
  await open('/notices');
  await tapText('New notice');
  await type('title', 'Water');
  await tapText(t.publish);
  expect(sent()).not.toContain('/notices');
  await tap('voiceNote'); await tap('voiceNote');
  await tapText(t.publish);
  const n = demo.sent.find((x) => x.path === '/notices')!.body;
  expect([n.title, n.body, n.voiceKey]).toEqual(['Water', '', expect.stringMatching(/\.webm$/)]);
  await go('/expenses');
  await tapText('Add expense');
  await tap('speak'); await tap('speak');
  expect(screen.getByTestId('note').props.value).toBe('The bathroom tap is leaking since morning.');
});
test('property photo: one tap adds it to the card and the page; Edit removes it', async () => {
  await open('/properties');
  expect(screen.queryAllByTestId('propertyPhoto').length).toBe(0);
  await tap('addPhoto-prop1');
  const put = demo.sent.find((s) => s.method === 'PUT')!;
  expect([demo.sent[0].body.kind, put.path, put.body.photoKey]).toEqual(['properties', '/properties/prop1', demo.owner.properties[0].photo_key]);
  expect([put.body.name, put.body.address, put.body.pincode]).toEqual([demo.owner.properties[0].name, 'Baner Road', '411045']); // nothing else is lost
  expect(screen.getByTestId('propertyPhoto').props.source.uri).toBe('photo.jpg');
  expect(screen.queryByTestId('addPhoto-prop1')).toBeNull();
  await go('/properties/prop1');
  expect(screen.queryAllByTestId('propertyPhoto').length).toBe(1);
  await go('/properties');
  await fireEvent.press(screen.getAllByLabelText(t.editProperty)[0]); await settle();
  await tap('removePhoto'); await tap('save');
  expect([demo.owner.properties[0].photo_key, screen.queryAllByTestId('propertyPhoto').length]).toEqual([null, 0]);
});
test('from one flat to another shows the other one', async () => {
  await open('/flats/flat31');
  await go('/flats/flat32');
  expect(has(/302/)).toBe(true);
  expect(has(/301/)).toBe(false);
});
test('search opens the flat', async () => {
  await open();
  await label('Search');
  await type('searchText', '301');
  await tapText('Search');
  expect(nav.path).toMatch(/^\/flats\//);
});

describe('login (ADR-046, ADR-033)', () => {
  const login = async (p: Partial<React.ComponentProps<typeof LoginScreen>> = {}) => { demo.signedIn = false; await db.auth.signOut(); await show(<LoginScreen s={new AppSession()} {...p} />); await settle(); };
  test.each([320, 1280])('the owner has email + password, Google and mobile number (%i px)', async (w) => {
    size(w);
    const otp = jest.spyOn(db.auth, 'signInWithOtp');
    await login();
    for (const gone of [/Choose how/, /Forgot/, /Create an account/, /By continuing/]) expect(has(gone)).toBe(false);
    await tapText('Sign in with mobile number');
    expect(has('Continue with Google')).toBe(true);
    await type('otpPhone', '9876543210');
    await tap('sendCode');
    expect(otp).toHaveBeenCalledWith({ phone: '+919876543210' });
    expect(has(/\+919876543210/)).toBe(true);
    await tapText('Resident');
    expect(screen.getByTestId('residentPassword')).toBeTruthy();
    otp.mockRestore();
  });
  test('the owner signs in with email and password; mistakes and a refusal are shown', async () => {
    const signIn = jest.spyOn(db.auth, 'signInWithPassword');
    await login();
    await type('email', 'asha'); await tap('ownerSignIn');
    expect([has(t.invalidEmail), has(t.required), signIn.mock.calls.length]).toEqual([true, true, 0]);
    await type('email', ' asha@example.in '); await type('password', 'wrong'); await tap('ownerSignIn');
    expect([signIn.mock.calls[0][0], alerts()]).toEqual([{ email: 'asha@example.in', password: 'wrong' }, 1]);
    await tapText('Resident');
    expect([screen.queryByTestId('email'), screen.queryByTestId('password')]).toEqual([null, null]);
    signIn.mockRestore();
  });
  test('the first screen has four logins; Operator opens the operator website', async () => {
    await login();
    expect([has('Owner / admin'), has('Resident'), has('Caretaker'), has('Operator'), screen.getAllByRole('radio').length]).toEqual([true, true, true, true, 3]);
    await tapText('Operator');
    expect(openUrl).toHaveBeenLastCalledWith('https://flatapp-ops.vercel.app', true);
  });
  test('a resident has two fields and no Google; a refusal is shown', async () => {
    await login({ notice: 'Your access has ended' });
    expect(has('Your access has ended')).toBe(true);
    await tapText('Resident');
    expect(has(/Google/)).toBe(false);
    demo.answers['/resident/login'] = new Response(JSON.stringify({ code: 'WRONG_LOGIN', message: 'Login ID or password is not right.' }), { status: 401 });
    await type('residentPhone', '9876543210'); await type('residentPassword', 'kmpt4827 '); await tap('residentSignIn');
    expect(demo.sent[0].body).toEqual({ phone: '+919876543210', password: 'kmpt4827' });
    expect(has('Login ID or password is not right.')).toBe(true);
  });
  test('the website hands a resident over with the token in the fragment; the phone app signs in itself', async () => {
    demo.answers['/resident/login'] = { refreshToken: 'a/b' };
    const fill = async () => { await tapText('Resident'); await type('residentPhone', '9876543210'); await type('residentPassword', 'x'); await tap('residentSignIn'); };
    await login(); await fill();
    expect(openUrl).toHaveBeenLastCalledWith(expect.stringMatching(/\/#rt=a%2Fb$/), true);
    const own = jest.fn(async () => {});
    await login({ residentSignIn: own }); await fill();
    expect(own).toHaveBeenCalledWith('a/b');
  });
});
describe('onboarding (ADR-047)', () => {
  test('every login gets the set-up form; an invite fills the name; another account can be used', async () => {
    demo.answers['/me'] = { onboarded: false, invite: { name: 'Asha Patil', planCode: 'PRO' } };
    const a = await signedIn();
    await show(<OnboardingScreen s={a} />);
    expect(screen.getByTestId('name').props.value).toBe('Asha Patil');
    await tapText('Finish setup');
    expect(demo.sent).toEqual([]);
    await type('org', 'Green Park'); await type('phone', '98765 43210'); await tapText('Finish setup');
    expect(demo.sent[0]).toEqual({ method: 'POST', path: '/onboarding', body: { name: 'Asha Patil', phone: '+919876543210', organizationName: 'Green Park' } });
    await tap('useAnotherAccount');
    expect(a.status).toBe('signedOut');
  });
});

const flat = (number: string, floor: number | null, more: Partial<Flat> = {}): Flat => ({ id: number, block_id: null, number, floor, type: '1BHK', area_sqft: null, status: 'VACANT', due: 0, overdue: 0, leaseMissing: false, occupant: null, ...more });
describe('add flats (P1-PROP-09)', () => {
  const two = (a: string, b = a) => [{ type: a }, { type: b }], short = (l: { number: string; floor: number; type: string }[]) => l.map((f) => `${f.number} ${f.floor} ${f.type}`);
  test('numbers go floor by floor; used numbers are skipped, typed ones are kept', () => {
    expect(short(planFlats({ 2: two('3BHK'), 0: two('SHOP'), 1: two('1RK', '2BHK'), 12: [{ type: '1BHK' }] }, []))).toEqual(['001 0 SHOP', '002 0 SHOP', '101 1 1RK', '102 1 2BHK', '201 2 3BHK', '202 2 3BHK', '1201 12 1BHK']);
    expect(planFlats({ 1: two('1BHK') }, ['101', '103']).map((f) => f.number)).toEqual(['102', '104']);
    expect(planFlats({ 1: [{ type: '1BHK' }, { type: '1BHK', number: ' a-7 ' }, { type: '1BHK' }] }, []).map((f) => f.number)).toEqual(['101', 'A-7', '103']);
    expect(planFlats({ 0: two('1BHK'), 1: two('1BHK') }, [], { prefix: '', per: 0 }).map((f) => f.number)).toEqual(['1', '2', '3', '4']);
  });
  test('new flats follow the numbers the building already has', () => {
    const next = (had: [string, number][], floor: number) => { const l = had.map(([n, f]) => flat(n, f)); return planFlats({ [floor]: two('1BHK') }, l.map((f) => f.number), numberingOf(l)).map((f) => f.number); };
    expect(next([['101', 1], ['201', 2], ['202', 2]], 3)).toEqual(['301', '302']);
    expect(next([['A-101', 1], ['A-201', 2]], 3)).toEqual(['A-301', 'A-302']);
    expect(next([['11', 1], ['12', 1], ['21', 2]], 3)).toEqual(['31', '32']);
    expect(next([['1', 0], ['2', 0], ['3', 1], ['4', 1]], 2)).toEqual(['5', '6']);
    expect(next([['101', 1], ['102', 1]], 1)).toEqual(['103', '104']);
    expect(next([], 1)).toEqual(['101', '102']);
  });
  test('letters: one for all, or one for each type with its own count', () => {
    const mix = (n: any, taken: string[] = []) => planFlats({ 1: [...two('ROOM'), { type: '1RK' }], 2: [{ type: 'ROOM' }, { type: '1RK' }] }, taken, n).map((f) => f.number);
    expect(mix({ prefix: 'S', per: 100 })).toEqual(['S101', 'S102', 'S103', 'S201', 'S202']);
    expect(mix({ prefix: 's', per: 0, start: 11 })).toEqual(['S11', 'S12', 'S13', 'S14', 'S15']);
    const letters = { ROOM: 'S', '1RK': 'D' };
    expect(mix({ prefix: '', per: 100, letters })).toEqual(['S101', 'S102', 'D101', 'S201', 'D201']);
    expect(mix({ prefix: '', per: 0, letters })).toEqual(['S1', 'S2', 'D1', 'S3', 'D2']);
    expect(mix({ prefix: '', per: 0, letters }, ['S1', 'S2', 'D7', '40'])).toEqual(['S3', 'S4', 'D8', 'S5', 'D9']); // goes on after its own letter
    expect(mix({ prefix: '', per: 0, letters: { ROOM: 'S' } })).toEqual(['S1', 'S2', '1', 'S3', '2']); // a type without a letter
  });
  test('a building with a letter for each type is continued the same way; a ground-floor row goes on 4, 5', () => {
    const more = (l: Flat[], floor: number, types: string[]) => planFlats({ [floor]: types.map((type) => ({ type })) }, l.map((f) => f.number), numberingOf(l)).map((f) => f.number);
    const r = (n: string, f: number, type: string) => flat(n, f, { type });
    expect(more([r('S101', 1, 'ROOM'), r('S102', 1, 'ROOM'), r('D101', 1, '1RK')], 2, ['ROOM', 'ROOM', '1RK'])).toEqual(['S201', 'S202', 'D201']);
    expect(more([r('S1', 0, 'ROOM'), r('S2', 0, 'ROOM'), r('D1', 0, '1RK')], 0, ['ROOM', '1RK'])).toEqual(['S3', 'D2']);
    expect(more([r('1', 0, 'ROOM'), r('2', 0, 'ROOM'), r('3', 0, 'ROOM')], 0, ['ROOM', 'ROOM'])).toEqual(['4', '5']);
    expect(more([r('001', 0, 'ROOM')], 0, ['ROOM'])).toEqual(['002']);
  });
  let saved: Rec | undefined;
  const form = async (p: Partial<React.ComponentProps<typeof AddFlats>> & { max?: number } = {}) => {
    saved = undefined;
    await show(<View />);
    void openDialog((close) => <AddFlats title="Add flats" mode="new" had={[]} wings={[]} {...p} planRoom={async () => ({ used: 0, max: p.max ?? null })} save={async (b) => { saved = b; }} close={close} />);
    await settle();
  };
  const numbers = () => saved!.flats.map((f: Rec) => `${f.number} ${f.type}`);
  test.each([1400, 320])('a new building: floors, flats on each, type; ready to create at once (%i px)', async (w) => {
    size(w, w < 400 ? 1.3 : 1);
    await form();
    const next = async () => { if (w < 700) await tapText('Next'); };
    expect(has('Create 6 flats')).toBe(w > 700);
    await type('floors', '2'); await tapText('Shops'); await next();
    await label('More: Flats on each floor'); await tapText('1BHK'); await next(); await next();
    expect(has('Create 9 flats')).toBe(true);
    await tapText('Create 9 flats');
    expect(numbers()).toEqual(['001 SHOP', '002 SHOP', '003 SHOP', '101 1BHK', '102 1BHK', '103 1BHK', '201 1BHK', '202 1BHK', '203 1BHK']);
    expect(saved!.newBlockName).toBeNull();
  });
  test('tap a flat: change it on every floor, or only there; add and remove on one floor', async () => {
    await form();
    await type('floors', '2');
    await tap('slot1-1'); await tap('type3BHK');
    await tap('slot2-0'); await tapText('Only this flat'); await tap('type1RK');
    await label('Add a flat on Floor 2');
    await tap('slot1-0'); await tapText('Only this flat'); await tapText('Remove');
    await tapText('Create 4 flats');
    expect(numbers()).toEqual(['101 3BHK', '201 1RK', '202 3BHK', '203 3BHK']);
  });
  test('a number can be typed; one used twice stops the save', async () => {
    await form();
    await type('floors', '1');
    await tap('slot1-0'); await type('slotNumber', '102A');
    await tap('slot1-1'); await type('slotNumber', '102a');
    expect(has(/used twice: 102A/)).toBe(true);
    await tapText('Create 2 flats');
    expect(saved).toBeUndefined();
    await type('slotNumber', '7'); await tapText('Create 2 flats');
    expect(numbers()).toEqual(['102A 2BHK', '7 2BHK']);
  });
  test('numbers can run 1, 2, 3', async () => {
    await form();
    await type('floors', '2'); await tapText('1, 2, 3…'); await tapText('Create 4 flats');
    expect(numbers()).toEqual(['1 2BHK', '2 2BHK', '3 2BHK', '4 2BHK']);
  });
  test.each([1400, 320])('single rooms with a letter: S101 or S1, from any number (%i px)', async (w) => {
    size(w, w < 400 ? 1.3 : 1);
    await form();
    const next = async () => { if (w < 700) await tapText('Next'); };
    await type('floors', '2'); await next(); await tapText('Single room'); await next();
    await tapText('One letter'); await type('letter', 's1');
    expect([has('S101, S102…'), has('S1, S2, S3…')]).toEqual([true, true]);
    await tapText('S1, S2, S3…'); await type('start', '5'); await next(); await tapText('Create 4 flats');
    expect(numbers()).toEqual(['S5 ROOM', 'S6 ROOM', 'S7 ROOM', 'S8 ROOM']);
  });
  test('a letter for each type: S for single rooms and D for 1RK are filled in and can be changed', async () => {
    await form();
    await type('floors', '1'); await tapText('Single room');
    await tap('slot1-1'); await tap('type1RK');
    await tapText('A letter for each type');
    expect([screen.getByTestId('letterROOM').props.value, screen.getByTestId('letter1RK').props.value, screen.queryByTestId('letter2BHK')]).toEqual(['S', 'D', null]);
    await type('letter1RK', 'k'); await tapText('Create 2 flats');
    expect(numbers()).toEqual(['S101 ROOM', 'K101 1RK']);
  });
  test('add floor: on top, with the same flats as the floor below', async () => {
    await form({ mode: 'floor', had: [flat('001', 0), flat('101', 1), flat('102', 1, { type: '2BHK' }), flat('201', 2, { type: '3BHK' }), flat('202', 2, { type: 'OFFICE' })] });
    expect([has('Floor 3'), has('Floor 1'), has('What is on the ground floor?')]).toEqual([true, false, false]);
    await label('More: How many floors to add?');
    await tapText('Create 4 flats');
    expect(numbers()).toEqual(['301 3BHK', '302 OFFICE', '401 3BHK', '402 OFFICE']);
  });
  test('wings: a new one needs a name that is still free', async () => {
    await form({ mode: 'wing', wings: ['A'] });
    await tapText('Create 6 flats');
    expect(saved).toBeUndefined();
    await type('wing', 'a');
    expect(has(/already have/)).toBe(true);
    await type('wing', ' B '); await tapText('Create 6 flats');
    expect(saved!.newBlockName).toBe('B');
    await form();
    expect(screen.queryByTestId('wing')).toBeNull();
    await tapText('This property has wings or blocks'); await type('wing', 'A'); await tapText('Create 6 flats');
    expect(saved!.newBlockName).toBe('A');
  });
  test('warns and stays locked past the plan limit', async () => {
    await form({ max: 1 });
    expect(has(/your plan allows 1/)).toBe(true);
    await tapText('Create 6 flats');
    expect(saved).toBeUndefined();
  });
  test('property page: Add floor on the building, + on a floor fills in the flat, Add flats asks in plain words', async () => {
    await open('/properties/prop1', 1280);
    await fireEvent.press(screen.getAllByTestId('addFloor')[0]); await settle();
    expect(has('How many floors to add?')).toBe(true);
    await tapText('Cancel');
    const plus = screen.getAllByLabelText(/^Add a flat on /)[0], on = plus.props['aria-label'] ?? plus.props.accessibilityLabel;
    await fireEvent.press(plus); await settle();
    expect(screen.getByTestId('number').props.value).toMatch(/\d/);
    if (on) expect(`Add a flat on Floor ${screen.getByTestId('floor').props.value}`).toBe(on);
    await tap('save');
    expect(demo.sent.map((x) => x.path)).toContain('/flats');
    await tapText(t.addFlats);
    for (const x of [/^Add a floor/, 'Add one flat', 'Add another wing or block', 'Import from Excel']) expect([x, has(x)]).toEqual([x, true]);
    await tapText('Add another wing or block');
    expect(screen.getByTestId('wing')).toBeTruthy();
  });
  test('the sample account is on the unlimited plan: a big building can be created', async () => {
    await open('/properties/prop1', 1280);
    await tapText(t.addFlats); await tapText('Add another wing or block');
    await type('wing', 'Z'); await type('floors', '12');
    expect(has(/your plan allows/)).toBe(false);
    await tapText('Create 24 flats');
    expect(demo.sent.at(-1)!.body.flats).toHaveLength(24);
  });
  test('the sample account keeps what is added, renamed and deleted, until it starts again', async () => {
    await open('/properties/prop1', 1280);
    await tapText(t.addFlats); await tapText('Add another wing or block');
    await type('wing', 'Z'); await type('floors', '12'); await tapText('Create 24 flats');
    expect([has('Z'), has('1202'), has('24 flats · 0 occupied · 24 vacant')]).toEqual([true, true, true]);
    await tap('flatMenu' + demo.owner.flats.find((f) => f.number === '1202')!.id); await tapText('Delete'); await tapText('Delete');
    expect([has('1202'), has('23 flats · 0 occupied · 23 vacant')]).toEqual([false, true]);
    await go('/flats'); await type('find', '1201');
    expect(has(/Z.*1201/)).toBe(true);
    await go('/properties');
    expect(has(t.flatsSummary(36, 8))).toBe(true);
    resetDemo('owner');
    await open('/properties/prop1', 1280);
    expect(has('1201')).toBe(false);
  });
  test('the sample account refuses a flat number used twice and a flat with a tenant, like the server', () => {
    const l = sampleOwner(), one = { propertyId: 'prop1', blockId: 'blockB', number: '101', floor: 1, type: '2BHK', areaSqft: null };
    expect(() => ownerSave(l, 'POST', '/flats', one)).toThrow(/already exists/);
    expect(() => ownerSave(l, 'DELETE', '/flats/flat31')).toThrow(/lease/);
    expect(() => ownerSave(l, 'DELETE', '/properties/prop1')).toThrow(/flats first/);
    const { id } = ownerSave(l, 'POST', '/properties', { name: 'New home', city: 'Pune' })!;
    ownerSave(l, 'POST', '/flats', { ...one, propertyId: id, blockId: null });
    ownerSave(l, 'PUT', '/blocks/blockB', { name: 'C Wing' });
    expect(l.properties.find((p) => p.id === id)!.flats).toEqual([{ status: 'VACANT' }]);
    expect(l.flats.find((f) => f.id === 'flat31')!.blocks.name).toBe('C Wing');
    expect(ownerSave(l, 'PUT', '/flats/flat31/reminders', {})).toBeNull();
  });
});
describe('building view', () => {
  test('menus: rename or delete the block, edit a flat; an occupied flat cannot be deleted', async () => {
    const calls: string[] = [];
    await show(<BuildingView title="A" flats={[flat('101', 1), flat('102', 1, { status: 'OCCUPIED' })]} matches={() => true} onOpen={(f) => calls.push('open ' + f.number)} onRenameBlock={() => calls.push('rename')} onDeleteBlock={() => calls.push('delete block')} onEditFlat={(f) => calls.push('edit ' + f.number)} onDeleteFlat={(f) => calls.push('delete ' + f.number)} />);
    await label('Block options'); await tapText('Rename block');
    await tap('flatMenu101'); await tapText('Delete');
    await tap('flatMenu102');
    expect(has('End the lease before deleting this flat')).toBe(true);
    await tapText('Edit');
    expect(calls).toEqual(['rename', 'delete 101', 'edit 102']);
  });
  test('only the top floor can be deleted, and never the last one', async () => {
    const gone = jest.fn(), view = (l: Flat[]) => show(<BuildingView title="A" flats={l} matches={() => true} onOpen={() => {}} onDeleteFloor={gone} />);
    await view([flat('101', 1), flat('201', 2)]);
    await label('Block options'); await tapText('Delete Floor 2');
    expect(gone).toHaveBeenCalledWith(2);
    await view([flat('101', 1)]);
    expect(has('Block options')).toBe(false);
  });
  test('top floor first, flats without a floor last, a tap opens the flat; lease missing is not vacant', async () => {
    const opened = jest.fn();
    await show(<BuildingView title="A" flats={[flat('001', 0), flat('X', null), flat('201', 2, { status: 'OCCUPIED' }), flat('101', 1, { leaseMissing: true, occupant: 'Kunal' })]} matches={() => true} onOpen={opened} />);
    expect(screen.getAllByText(/^(Floor \d|Ground|Other)$/).map((x) => x.props.children)).toEqual(['Floor 2', 'Floor 1', 'Ground', 'Other']);
    expect(has('4 flats · 1 occupied · 3 vacant')).toBe(true);
    expect(has('Lease missing')).toBe(true);
    expect(has('Kunal')).toBe(true);
    await tapText('201');
    expect(opened).toHaveBeenCalledWith(expect.objectContaining({ number: '201' }));
  });
});

test('first bill due date follows the server rule (ADR-040)', () => {
  const due = (start: string, day: number) => firstBillDue(start, day, '2026-12-20');
  expect([due('2026-12-20', 5), due('2026-12-25', 5), due('2027-01-01', 5), due('2026-08-01', 28), due('2026-08-01', 5)]).toEqual(['2026-12-20', '2026-12-25', '2027-01-05', '2026-12-28', '2026-12-20']);
});
test('after an invite: website, login ID and password to share; the WhatsApp text has all three (ADR-050)', async () => {
  await show(<View />);
  void showInvited({ name: 'Rahul Sharma', phone: '+919876543210', invite: { id: 'i1', appUrl: 'https://app.test', password: 'KMPT4827' } });
  await settle();
  expect([has('https://app.test'), has('9876543210'), has('KMPT4827')]).toEqual([true, true, true]);
  await tapText('Share on WhatsApp');
  const url = decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0]);
  expect(url).toMatch(/^https:\/\/wa\.me\/919876543210\?text=Hello Rahul Sharma.*https:\/\/app\.test\nLogin ID: 9876543210\nPassword: KMPT4827/);
});
describe('invite tenant never leaves a tenant without a lease', () => {
  const start = async (status: string, people: Rec[] = []) => {
    demo.answers['/occupants/onboard'] = { id: 'x', occupantId: 'new1' };
    for (const p of ['/occupants', '/occupants/x/invite', '/occupants/new1/invite', '/occupants/o1/invite']) demo.answers[p] = { id: 'x', appUrl: 'https://app.test' };
    await show(<View />);
    void tenantForm({
      inviteTenant: true, flats: [{ id: 'f1', number: '305', status, blocks: null, properties: { name: 'Sunrise' } }],
      occupantsOf: async () => { const b = demo.sent.find((x) => x.path.endsWith('/onboard'))?.body; return [...people, ...(b ? [{ id: 'new1', name: b.name, phone: b.phone, kind: 'TENANT' }] : [])]; },
    });
    await settle();
    await tap('flat'); await tapText(/305/);
  };
  const who = async () => { await type('name', 'Asha Patil'); await type('phone', '9876543210'); };
  test('vacant flat: rent is asked and tenant + lease are saved together', async () => {
    await start('VACANT');
    await who(); await tap('save');
    expect(sent()).toEqual([]);
    await type('rent', '15000'); await tap('save');
    expect(sent()).toEqual(['/invites/check', '/occupants/onboard', '/occupants/new1/invite']);
    expect(demo.sent[1].body).toMatchObject({ monthlyRent: 15000, flatId: 'f1' });
  });
  test('light meter: left empty sends nothing; a reading goes with the lease', async () => {
    await start('VACANT');
    await who(); await type('rent', '15000');
    expect(has('Reading date')).toBe(false); // only once a reading is typed
    await type('meter', '1500.5'); expect(has('Reading date')).toBe(true);
    await tap('save');
    expect(demo.sent[1].body).toMatchObject({ meterReading: '1500.5', meterReadOn: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/) });
  });
  test('light meter: a wrong number stops the save', async () => {
    await start('VACANT');
    await who(); await type('rent', '15000'); await type('meter', 'abc'); await tap('save');
    expect(sent()).toEqual([]);
  });
  test('a tenant already there without a lease only gets the lease', async () => {
    await start('VACANT', [{ id: 'o1', name: 'Kunal', phone: '+919876543210', kind: 'TENANT' }]);
    expect(has(/has no lease yet/)).toBe(true);
    await type('rent', '15000'); await tap('save');
    expect(sent()).toEqual(['/invites/check', '/leases', '/occupants/o1/invite']);
    expect(demo.sent[1].body.occupantId).toBe('o1');
  });
  test('occupied flat: no rent fields, no second lease', async () => {
    await start('OCCUPIED');
    expect(screen.queryByTestId('rent')).toBeNull();
    await who(); await tap('save');
    expect(sent()).toEqual(['/invites/check', '/occupants', '/occupants/x/invite']);
  });
  test('a failed invite can be tried again without a second tenant or lease', async () => {
    await start('VACANT');
    const ok = demo.answers['/occupants/new1/invite'];
    demo.answers['/occupants/new1/invite'] = new Response(JSON.stringify({ code: 'X', message: 'Invite failed' }), { status: 409 });
    await who(); await type('rent', '15000'); await tap('save');
    expect(has('Invite failed')).toBe(true);
    demo.answers['/occupants/new1/invite'] = ok;
    await tap('save');
    expect(sent()).toEqual(['/invites/check', '/occupants/onboard', '/occupants/new1/invite', '/invites/check', '/occupants/new1/invite']);
  });
});
describe('KYC review (ADR-036)', () => {
  test('a rejection needs a reason', async () => {
    const done = jest.fn();
    await show(<KycReviewCard o={{ id: 'o1', name: 'Rahul', kyc_status: 'SUBMITTED' }} onDone={done} />);
    expect(has('KYC submitted — waiting for your review')).toBe(true);
    await tap('rejectKyc'); await tap('save');
    expect(demo.sent).toEqual([]);
    await type('rejectReason', 'PAN photo blurry'); await tap('save');
    expect(demo.sent).toEqual([{ method: 'POST', path: '/occupants/o1/kyc/review', body: { approve: false, reason: 'PAN photo blurry' } }]);
    expect(done).toHaveBeenCalled();
  });
  test('decided: no buttons, just the state', async () => {
    await show(<KycReviewCard o={{ id: 'o1', name: 'Rahul', kyc_status: 'REJECTED', kyc_reject_reason: 'PAN blurry' }} onDone={() => {}} />);
    expect(has('KYC rejected: PAN blurry')).toBe(true);
    expect(screen.queryByTestId('approveKyc')).toBeNull();
  });
});
test('occupant row: details and call, a tap opens the person (P1-OCC-01)', async () => {
  const tapped = jest.fn();
  await show(<OccupantRow o={{ id: 'o1', name: 'Rahul Sharma', phone: '+919876543210', status: 'ACTIVE', flats: { number: '905', blocks: { name: 'A' }, properties: { name: 'Green Park' } }, leases: [], invoices: [] }} onPress={tapped} />);
  expect([has('Rahul Sharma'), has('+919876543210'), has('A-905 · Green Park')]).toEqual([true, true, true]);
  await tap('callo1');
  expect(openUrl).toHaveBeenLastCalledWith('tel:+919876543210', true);
  await tapText('Rahul Sharma');
  expect(tapped).toHaveBeenCalled();
});
describe('payment screenshots (ADR-037, ADR-038)', () => {
  const proof = { id: 'p1', amount: 3870.97, utr: '123456789012', file_key: 'proofs/o/x.png', created_at: '2026-12-08T10:00:00Z', occupants: { name: 'ganesh' }, flats: { number: '101', properties: { name: 'Sai Heights' } }, invoices: { invoice_no: 'INV-1', period: '2026-12' } };
  test('reject needs a reason; approve asks first', async () => {
    const done = jest.fn();
    await show(<ProofCards rows={[proof]} onDone={done} />);
    expect([has(/ganesh · Sai Heights · 101/), has(/UTR 123456789012/)]).toEqual([true, true]);
    await tap('rejectProof-p1'); await tap('save');
    expect(demo.sent).toEqual([]);
    await type('rejectPaymentReason', 'Amount not received'); await tap('save');
    expect(demo.sent).toEqual([{ method: 'POST', path: '/payment-proofs/p1/reject', body: { reason: 'Amount not received' } }]);
    expect(done).toHaveBeenCalledTimes(1);
    await tap('approveProof-p1');
    expect(has(/Did you receive it/)).toBe(true);
    expect(demo.sent).toHaveLength(1);
    await tap('confirm');
    expect(sent()[1]).toBe('/payment-proofs/p1/approve');
    expect(done).toHaveBeenCalledTimes(2);
  });
  test('warnings show as chips; a clean read shows verified', async () => {
    await show(<><AiCheck read={{ ok: true, utr: '123456789012' }} flags={[]} /><AiCheck read={{ ok: true, utr: '999999999999', payeeUpi: 'x@ybl' }} flags={['UTR_CHANGED', 'PAYEE_MISMATCH']} /><AiCheck read={null} flags={['READ_FAILED']} /></>);
    for (const x of ['Screenshot verified ✓', 'UTR changed by resident (screenshot: 999999999999)', 'Paid to another UPI ID (x@ybl)', "Couldn't verify screenshot"]) expect([x, has(x)]).toEqual([x, true]);
  });
});
const page = async (ui: React.ReactElement) => { s = await signedIn(); await show(<OwnerCtx.Provider value={s}>{ui}</OwnerCtx.Provider>); await settle(); };
test('police certificate: download only for a verified tenant (ADR-043)', async () => {
  const r = (id: string, status: string, certificate_key: string | null) => ({ id, status, submitted_at: '2026-12-09T10:00:00Z', certificate_key, owner_seen_at: null, occupants: { name: 'Asha Patil', phone: '+919876543210' }, flats: { number: '101', properties: { name: 'Sunrise' } } });
  await page(<PoliceTable list={[r('a', 'SUBMITTED', null), r('b', 'APPROVED', 'police/o/c.pdf')]} onChanged={() => {}} />);
  expect([has('Submitted'), has('Verified')]).toEqual([true, true]);
  expect(screen.queryByTestId('download-a')).toBeNull();
  expect(screen.getByTestId('download-b')).toBeTruthy();
});
describe('rent agreement (ADR-044)', () => {
  const profile = { owner: { name: 'Owner' }, witness: { name: 'W1' } }, docs = { proofType: 'INDEX_II', ownershipKey: 'agreements/o/i.pdf', electricityKey: 'agreements/o/e.pdf' };
  const apply = (o: { saved?: boolean; open?: Rec; onDone?: (m: string) => void } = {}) => page(<ApplyForm flatId="f1" onDone={o.onDone ?? (() => {})} onOwnerDetails={() => {}} prefill={{
    flat: 'Sunrise · 101', propertyId: 'p1', propertyAddress: 'MG Road, Pune', areaSqft: 850.5, lease: { id: 'l1', startDate: '2026-12-01', endDate: null, rent: 15000, deposit: 50000 }, tenant: { name: 'Asha Patil', phone: '+919876543210' },
    profile: o.saved === false ? null : profile, propertyDocs: o.saved === false ? null : docs, open: o.open ?? null,
  }} />);
  const open = (status: string, fixBy?: string) => ({ id: 'a1', status, fixBy, rejectReason: 'Wrong rent', ownerPart: { terms: { startDate: '2026-12-01', endDate: '2027-10-31', rent: 14000, deposit: 50000 }, witness: { name: 'W1' } } });
  test('download only once registered', async () => {
    const r = (id: string, status: string) => ({ id, flat_id: 'f', status, sent_at: '2026-12-12T10:00:00Z', owner_seen_at: 'x', owner_part: {}, agreement_key: status === 'REGISTERED' ? 'agreements/o/r.pdf' : null, occupants: { name: 'Asha', phone: '+919876543210' }, flats: { number: '101' } });
    await page(<AgreementTable list={[r('a', 'SUBMITTED'), r('b', 'REGISTERED')]} onChanged={() => {}} />);
    expect(has('Registered')).toBe(true);
    expect(screen.queryByTestId('download-a')).toBeNull();
    expect(screen.getByTestId('download-b')).toBeTruthy();
  });
  test('with everything saved only the terms are asked, filled from the lease', async () => {
    const done = jest.fn();
    await apply({ onDone: done });
    expect([screen.queryByTestId('agrNext-owner'), screen.queryByTestId('agrNext-docs')]).toEqual([null, null]);
    expect(has('Period: 11 months')).toBe(true);
    await tap('agrNext-terms');
    const { method, path, body } = demo.sent[0];
    expect([method, path, body.flatId, body.witness ?? null]).toEqual(['POST', '/rent-agreements', 'f1', null]);
    expect(body.terms).toMatchObject({ endDate: '2027-10-31', months: 11, rent: '15000' });
    expect(done).toHaveBeenCalled();
  });
  test('the first time owner details are asked and needed', async () => {
    await apply({ saved: false });
    await tap('agrNext-owner');
    expect(demo.sent).toEqual([]);
    expect(screen.getAllByText('Upload this document')).toHaveLength(4);
  });
  test('locked once the tenant has submitted; open again when sent back to the owner', async () => {
    await apply({ open: open('SUBMITTED') });
    expect(screen.queryByTestId('agrNext-terms')).toBeNull();
    await apply({ open: open('REJECTED', 'TENANT') });
    expect(screen.queryByTestId('agrNext-terms')).toBeNull();
    await apply({ open: open('REJECTED', 'OWNER') });
    expect(has('Reason: Wrong rent')).toBe(true);
    await tap('agrNext-terms');
    expect([demo.sent[0].method, demo.sent[0].path]).toEqual(['PUT', '/rent-agreements/a1']);
  });
});

describe('call button', () => {
  const device = jest.requireMock('../src/device');
  test('a phone dials at once', async () => {
    await open('/occupants');
    await tap('callocc0');
    expect(openUrl).toHaveBeenLastCalledWith('tel:+919822010000', true);
  });
  test('a computer shows the number, to copy or send to WhatsApp', async () => {
    device.canCall.mockReturnValue(false);
    try {
      await open('/occupants', 1280);
      (openUrl as jest.Mock).mockClear();
      await tap('callocc0');
      expect([has('98220 10000'), has(/^Call Priyanka/), (openUrl as jest.Mock).mock.calls.length]).toEqual([true, true, 0]);
      await tapText('WhatsApp');
      expect(openUrl).toHaveBeenLastCalledWith('https://wa.me/919822010000');
      await tapText('Copy number');
      expect(jest.requireMock('expo-clipboard').setStringAsync).toHaveBeenLastCalledWith('+919822010000');
    } finally { device.canCall.mockReturnValue(true); }
  });
});
test('share login from the tenant page: asks first, then shows a new password (ADR-050)', async () => {
  await open('/occupants/occ0');
  await tap('shareLogin');
  expect([has(/old password stops working/), sent()]).toEqual([true, []]);
  await tap('confirm');
  expect([sent(), has('KMPT4827')]).toEqual([['/invites/i0/password'], true]);
  await go('/occupants/occ1'); // never invited
  await tap('shareLogin');
  expect(sent().at(-1)).toBe('/occupants/occ1/invite');
});
describe('light bills (P3-OPR-06, ADR-049)', () => {
  const body = (path: string) => demo.sent.filter((x) => x.path === path).at(-1)?.body;
  test('photo → flat and reading → units × price → bill; then the next meter', async () => {
    await open('/meters');
    await tap('meterPhoto');
    expect(body('/meter-readings/scan')).toEqual({ fileKey: 'sample/1', qr: 'qr' });
    expect([screen.getByTestId('reading').props.value, has('118 units × ₹8.50'), has('₹1,003.00'), has(/Check this number/)]).toEqual(['8530', true, true, true]);
    await tap('moreOptions'); await type('rate', '9'); await settle();
    expect(has('₹1,062.00')).toBe(true);
    await tap('save');
    expect(body('/meter-readings')).toMatchObject({ flatId: 'flat32', reading: '8530', rate: '9', bill: true, newMeter: false, photoKey: 'sample/1', aiReading: 8530 });
    expect(has('Light bill made: ₹1,062.00')).toBe(true);
    await tapText('Share on WhatsApp');
    expect(decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0])).toMatch(/Last reading: 8412\nThis reading: 8530\nUnits used: 118 × ₹9\nAmount: ₹1,062\.00/);
    expect(has('1 left. Next: B Wing-303')).toBe(true);
    await tap('nextMeter');
    expect([has('New reading'), screen.getByTestId('reading').props.value]).toEqual([true, '648']);
  });
  test('photo not read, no sticker: the owner chooses the flat and types', async () => {
    demo.answers['/meter-readings/scan'] = { flatId: null, reading: null, problem: 'NOT_READ' };
    await open('/meters');
    await tap('meterPhoto');
    expect([has(/could not be read/), has(/sticker was not found/)]).toEqual([true, true]);
    await tap('save');
    expect([body('/meter-readings'), has('Required')]).toEqual([undefined, true]);
  });
  test('the upload fails (no network in the basement): typing still works', async () => {
    demo.answers['/files/upload-url'] = new Response(JSON.stringify({ code: 'X', message: 'Upload failed' }), { status: 500 });
    await open('/meters');
    await tap('meterflat32'); await tap('readingPhoto');
    expect(has(/could not be read/)).toBe(true);
    await type('reading', '8500'); await tap('save');
    expect(body('/meter-readings')).toMatchObject({ flatId: 'flat32', reading: '8500', photoKey: null });
  });
  test('a lower number is stopped until the meter is marked as changed', async () => {
    await open('/meters');
    await tap('meterflat32'); // one tap on a meter that is not read yet: the new reading, with the last number to compare
    expect([has('Last number'), has('8412')]).toEqual([true, true]);
    await type('reading', '10'); await tap('save');
    expect([has(/Less than the last reading \(8412\)/), body('/meter-readings')]).toEqual([true, undefined]);
    await tap('newMeter'); await tap('save');
    expect(body('/meter-readings')).toMatchObject({ reading: '10', newMeter: true });
    expect(has('Reading saved')).toBe(true);
  });
  test('typing goes from flat to flat; a reading far above the usual is questioned', async () => {
    await open('/meters');
    expect([has('1 of 3 meters read'), has('Empty flats (10)')]).toEqual([true, true]);
    expect(['todo', 'done', 'due'].map((v) => within(screen.getByTestId('show-' + v)).getByText(/^\d+$/).props.children)).toEqual([2, 1, 2]);
    await tap('meterflat32');
    expect(has('B Wing-302')).toBe(true);
    await type('reading', '8912'); await settle();
    expect(has(/500 units is much more than usual \(about 100\)/)).toBe(true);
    await type('reading', '8500'); await settle();
    expect([has(/much more than usual/), has('Save and bill ₹748.00')]).toEqual([false, true]);
    await tap('save'); await tap('nextMeter'); await type('reading', '600'); await tap('save');
    expect([body('/meter-readings').flatId, has(/Every meter is read/), screen.queryByTestId('nextMeter')]).toEqual(['flat33', true, null]);
  });
  test('not paid: a reminder to the tenant; search; a new owner sees the three steps', async () => {
    await open('/meters');
    await tap('show-due'); await label('Message on WhatsApp');
    expect(decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0])).toMatch(/Mohammed.*₹816 .*B Wing-302/);
    await type('meterSearch', 'priyanka'); await settle();
    expect([screen.queryByTestId('meterflat31') != null, screen.queryByTestId('meterflat32')]).toEqual([true, null]);
    for (const f of demo.owner.flats) f.meter_readings = [];
    demo.owner.org_settings[0].electricity_rate = null;
    await go('/'); await go('/meters');
    expect([has('Start in 3 steps'), has('Set the price of one unit')]).toEqual([true, true]);
  });
  test('not paid: the money is taken right there, for that light bill', async () => {
    await open('/meters');
    await tap('show-due'); await tap('takeMoneyflat32');
    expect(screen.getByTestId('amount').props.value).toBe('816.00');
    await tap('save');
    expect(body('/payments')).toMatchObject({ invoiceId: 'inv0', amount: '816.00' });
  });
  test('a meter that is read opens its old readings', async () => {
    await open('/meters');
    await tap('show-done'); await tap('meterflat31');
    expect([screen.queryByTestId('typeReading') != null, screen.queryByTestId('reading')]).toEqual([true, null]);
  });
  test('price per unit, stickers and deleting a mistake', async () => {
    await open('/meters');
    await tap('meterRate'); await type('rate', '7.25'); await tap('save');
    expect([body('/settings/electricity-rate'), has('₹7.25 per unit')]).toEqual([{ rate: '7.25' }, true]);
    await tap('meterStickers');
    expect(screen.getByTestId('printStickers')).toBeTruthy();
    await tapText('Close');
    await tap('meterflat32'); await tap('oldReadings'); await tap('deleteReading'); await tap('confirm');
    expect(demo.sent.at(-1)).toMatchObject({ method: 'DELETE', path: '/meter-readings/mr-flat32-0' });
  });
  test('main meter: the owner sees main − tenants, adds a reading and switches it in Settings', async () => {
    await open('/meters', 1200);
    // 480 units on the main meter, 125.5 read on the tenants' meters in the same days
    expect([has('480 units'), has('125.5 units'), has('354.5 units')]).toEqual([true, true, true]);
    await tap('mainAdd'); await type('reading', '20000'); await tap('save');
    expect(has(/Less than the last reading/)).toBe(true); // nothing sent
    await type('reading', '20700'); await tap('save');
    expect(body('/main-meter-readings')).toMatchObject({ propertyId: 'prop1', reading: '20700', newMeter: false });
    expect(has('220 units')).toBe(true); // the new period: no tenant reading in it yet
    await go('/settings'); await tapText('Billing rules');
    await act(async () => fireEvent(screen.getByLabelText('Shree Ganesh Residency'), 'valueChange', false)); await settle();
    expect(body('/properties/prop1/main-meter')).toEqual({ on: false });
    await go('/meters');
    expect(screen.queryByTestId('mainMeterprop1')).toBeNull();
  });
});
describe('old register (P1-OCC-09)', () => {
  test('a page is read into rows; wrong rows are marked; Add all sends what the owner checked', async () => {
    await open('/settings', 1200); await tapText('Old register');
    await tap('regGallery');
    expect(demo.sent.at(-1)!.path).toBe('/register/read');
    expect([has('3 rows found. Check them below.'), screen.getByTestId('regName0').props.value, screen.getByTestId('regPhone0').props.value, screen.getByTestId('regFamily0').props.value])
      .toEqual([true, 'Suresh Jadhav', '9823011111', 'Sunita Jadhav 9823011112 (Wife)']);
    expect(has('Written: Room 9')).toBe(true);
    await tap('regAddAll');
    expect([has('The mobile number must have 10 digits.'), has('Choose the flat of this row.'), demo.sent.some((x) => x.path === '/register/import')]).toEqual([true, true, false]);
    await type('regPhone1', '9823011114'); await tap('regRemove2');
    await tap('regAddAll');
    const rows = demo.sent.find((x) => x.path === '/register/import')!.body.rows;
    expect(rows).toHaveLength(2);
    expect(rows[0]).toMatchObject({ name: 'Suresh Jadhav', phone: '+919823011111', rent: '14000', deposit: '28000', startDate: '2024-06-01', family: [{ name: 'Sunita Jadhav', phone: '+919823011112' }] });
    expect(rows[1]).toMatchObject({ phone: '+919823011114', rent: '12500', deposit: null, startDate: null, family: [] });
    expect([has('2 tenants added. Rows still shown here need a correction.'), screen.queryByTestId('regRow0')]).toEqual([true, null]);
  });
  test('family text becomes people', () => {
    expect(people('Sita 9876543210 (Wife), Rohan (Son)\n +91 98765 43211 Asha')).toEqual([{ name: 'Sita', phone: '+919876543210' }, { name: 'Rohan', phone: null }, { name: 'Asha', phone: '+919876543211' }]);
  });
});
