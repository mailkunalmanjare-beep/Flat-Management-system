// P1-CTK-01 caretaker login and P1-OCC-12 room photos.
import React from 'react';
import { lang } from '../src/core/lang';
import { demo, resetDemo } from '../src/demo/server';
import { openUrl, pickPhoto } from '../src/device';
import { AppSession } from '../src/core/session';
import { LoginScreen } from '../src/owner/auth';
import { OwnerApp } from '../src/owner/app';
import { counts } from '../src/owner/ui';
import { fireEvent, newNav, screen, settle, show, signedIn, size, tap, tapText, type } from './kit';

let nav: ReturnType<typeof newNav>;
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const open = async (path: string, width = 360) => { size(width); nav = newNav(path); await show(<OwnerApp s={await signedIn()} nav={nav} />); await settle(); };
const sent = (path: string) => demo.sent.filter((x) => x.path === path);
const body = (path: string) => sent(path).at(-1)?.body as any;
const owing = () => { const i = demo.owner.invoices.find((x) => ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(x.status) && demo.owner.leases.some((l) => l.flat_id === x.flat_id && l.status === 'ACTIVE'))!; return i.flat_id as string; };
beforeEach(() => { resetDemo('owner'); counts.reset(); (openUrl as jest.Mock).mockClear(); (pickPhoto as jest.Mock).mockResolvedValue({ name: 'photo.jpg', bytes: new Uint8Array([1, 2]), uri: 'blob:photo' }); });
afterEach(() => lang.set('en'));

test('signs in from the login page with a mobile number and password', async () => {
  size(360);
  const app = new AppSession();
  await show(<LoginScreen s={app} />); await settle();
  await tapText('Caretaker');
  await type('residentPhone', '9822010077'); await type('residentPassword', 'RAJU4827'); await tap('caretakerSignIn');
  expect(body('/caretaker/login')).toEqual({ phone: '+919822010077', password: 'RAJU4827' });
  expect(app.me?.role).toBe('CARETAKER');
});
describe('the caretaker', () => {
  beforeEach(() => { demo.caretaker = true; });
  test.each([360, 1280])('sees only the daily work (%i px)', async (w) => {
    await open('/', w);
    expect([has('Hello, Raju'), has('Cash you took today'), has('Take money'), has('Read meter')]).toEqual([true, true, true, true]);
    expect([has('Reports'), has('Expenses'), has('Settings'), has('Rent received')]).toEqual([false, false, false, false]);
  });
  test.each(['/reports', '/expenses', '/settings', '/caretakers', '/flats/flat31', '/payments'])('cannot open the owner page %s', async (path) => {
    await open(path);
    expect([has('Profit'), has('Take advance rent'), has('Add expense'), has('Add caretaker')]).toEqual([false, false, false, false]);
    expect(demo.sent.filter((x) => x.method === 'GET' && /reports|expenses|caretakers$/.test(x.path))).toEqual([]);
  });
  test('takes cash, never more than is due, and sends the receipt', async () => {
    const flat = owing();
    await open('/money');
    await tap('cash-' + flat);
    const box = () => screen.getAllByLabelText(/How much cash/).at(-1)!;
    await fireEvent.changeText(box(), '99999999'); await settle(); await tap('save');
    expect([sent('/caretaker/payments').length, has(/Only .* is due/)]).toEqual([0, true]);
    await fireEvent.changeText(box(), '500'); await settle(); await tap('save');
    expect(body('/caretaker/payments')).toMatchObject({ flatId: flat, amount: expect.anything() });
    expect(Number(body('/caretaker/payments').amount)).toBe(500);
    await tap('paidWhatsapp');
    const text = decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0]);
    expect(text).toContain('500'); expect(text).not.toMatch(/undefined|NaN/);
  });
  test('reads a meter; a lower number is refused', async () => {
    await open('/meters');
    const read = (x: string) => Number(demo.owner.flats.find((f) => f.id === x)!.meter_readings?.[0]?.reading ?? 0);
    const id = screen.getAllByTestId(/^photo-/).map((n) => n.props.testID.slice(6) as string).find((x) => read(x) > 0)!, last = read(id);
    await tap('meter-' + id);
    await type('reading', String(last - 1)); await settle(); await tap('save');
    expect([sent('/caretaker/meter-readings').length, has(/lower than the last number/)]).toEqual([0, true]);
    await type('reading', String(last + 40)); await settle(); await tap('save');
    expect(body('/caretaker/meter-readings')).toMatchObject({ flatId: id });
    expect(Number(body('/caretaker/meter-readings').reading)).toBe(last + 40);
  });
  test('sees open complaints and cannot change them', async () => {
    await open('/complaints');
    expect([has('Kitchen sink is leaking and the cabinet below is wet'), has(/^Mark as/), has('Lift stops between floors')]).toEqual([true, false, false]);
  });
  test.each(['hi', 'mr'] as const)('every page is translated (%s)', async (l) => {
    lang.set(l);
    for (const p of ['/', '/money', '/meters', '/complaints']) { await open(p); expect([p, has(/Take money|Read meter|Cash you took|Everybody has paid/)]).toEqual([p, false]); }
  });
});

describe('the owner', () => {
  test('adds a caretaker and shares the login', async () => {
    await open('/caretakers');
    expect([has('Raju Pawar'), has('Cash taken this month')]).toEqual([true, true]);
    await tap('addCaretaker');
    await type('name', 'Sunil More'); await type('phone', '9822010088'); await tap('save');
    expect(body('/caretakers')).toMatchObject({ name: 'Sunil More', phone: '+919822010088', propertyIds: null });
    expect(has('KMPT4827')).toBe(true);
    await tap('shareCaretaker');
    const url = decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0]);
    expect(url).toContain('wa.me/919822010088'); expect(url).toContain('KMPT4827');
  });
  test.each([360, 1280])('sees who took a payment (%i px)', async (w) => {
    await open('/payments', w);
    expect(has('Taken by Raju Pawar')).toBe(true);
  });
  test('room photos: added to the right place and side, shown for both sides', async () => {
    await open('/room-photos/lease0');
    expect(screen.queryByTestId('shot-IN-WALLS')).not.toBeNull(); expect(screen.queryByTestId('shot-OUT-WALLS')).not.toBeNull();
    await tap('add-OUT-FAN');
    expect(body('/leases/lease0/room-photos')).toMatchObject({ stage: 'OUT', place: 'FAN' });
    expect(demo.owner.room_photos.filter((x) => x.place === 'FAN' && x.stage === 'OUT')).toHaveLength(1);
  });
  test('a photo that did not arrive says so and can be sent again', async () => {
    await open('/room-photos/lease0');
    const before = demo.owner.room_photos.length;
    demo.answers['POST /leases/lease0/room-photos'] = new Response('{"code":"X","message":"no"}', { status: 500 });
    await tap('add-IN-DOOR');
    expect([has('Not sent. Try again'), demo.owner.room_photos.length]).toEqual([true, before]);
    delete demo.answers['POST /leases/lease0/room-photos'];
    await tapText('Not sent. Try again');
    expect([has('Not sent. Try again'), demo.owner.room_photos.length]).toEqual([false, before + 1]);
  });
  test('a photo is deleted only after the question', async () => {
    const there = () => demo.owner.room_photos.some((x) => x.id === 'IN-FAN');
    await open('/room-photos/lease0');
    await tap('removeShot-IN-FAN');
    expect([has('Delete this photo?'), there()]).toEqual([true, true]);
    await tapText('Remove');
    expect(there()).toBe(false);
  });
  test('the flat page asks for room photos and opens the page', async () => {
    await open('/flats/flat31');
    await tap('roomStart');
    expect(nav.path).toMatch(/^\/room-photos\//);
  });
});
