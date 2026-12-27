// P1-I18N-01 the owner app in English, Hindi and Marathi; P1-NOT-07 the language of messages to tenants.
import React from 'react';
import { lang } from '../src/core/lang';
import type { Nav } from '../src/core/nav';
import { prefs } from '../src/core/prefs';
import { demo, resetDemo } from '../src/demo/server';
import { openUrl } from '../src/device';
import t, { TEXTS } from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { showInvited, tenantForm } from '../src/owner/occupant_dialogs';
import { counts } from '../src/owner/ui';
import { act, alerts, newNav, screen, settle, show, signedIn, size, tap, tapText, texts, type } from './kit';

const PATHS = ['/', '/late', '/leases-ending', '/collection', '/flats', '/properties', '/properties/prop1', '/flats/flat31', '/flats/flat34', '/invoices', '/invoices/inv0', '/payments', '/complaints', '/complaints/c1', '/more',
  '/occupants', '/occupants/occ0', '/residents', '/meters', '/notices', '/expenses', '/reports', '/police', '/agreements', '/agreements/owner', '/settings', '/security'];
let nav: Nav;
async function open(path = '/', width = 360) { size(width); const s = await signedIn(); nav = newNav(path); await show(<OwnerApp s={s} nav={nav} />); await settle(); }
const go = async (path: string) => { await act(async () => nav.go(path)); await settle(); };
const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0 || screen.queryAllByLabelText(x).length > 0;
const sentTo = (path: string) => demo.sent.filter((x) => x.path === path).at(-1)?.body as any;
const whatsapp = () => decodeURIComponent((openUrl as jest.Mock).mock.calls.at(-1)[0]);
beforeEach(() => { resetDemo('owner'); counts.reset(); });
afterEach(() => lang.set('en', false));

/** English texts that are written differently in the language: none of them may stay on the screen. */
const english = (code: 'hi' | 'mr') => new Set(Object.entries(TEXTS.en).filter(([k, v]) => typeof v === 'string' && v !== (TEXTS[code] as any)[k]).map(([, v]) => v as string));
describe.each([[320, 'hi'], [360, 'mr'], [1280, 'hi'], [1280, 'mr']] as const)('at %i px in %s', (width, code) => {
  test('every screen opens and no English label is left', async () => {
    await open('/', width);
    await act(async () => lang.set(code, false)); await settle();
    const en = english(code), left: unknown[] = [];
    for (const path of PATHS) {
      await go(path);
      expect([path, screen.queryAllByTestId('spinner').length, alerts(), texts(/undefined|NaN|\[object/)]).toEqual([path, 0, 0, []]);
      for (const x of texts(/[A-Za-z]{3}/).flat()) if (en.has(x)) left.push([path, x]);
    }
    expect(left).toEqual([]);
  }, 60000);
});
test('the language is chosen in More, stays on the page and is remembered', async () => {
  await open('/more');
  await tap('lang-hi');
  expect([nav.path, has(TEXTS.hi.navOccupants), t.save, await prefs.get('locale')]).toEqual(['/more', true, TEXTS.hi.save, 'hi']);
  await tap('lang-mr');
  expect([has(TEXTS.mr.navOccupants), t.save]).toEqual([true, TEXTS.mr.save]);
  await tap('lang-en');
  expect(has('Tenants') || has(TEXTS.en.navOccupants)).toBe(true);
});
test('the login page offers the three languages', async () => {
  size(360); const s = await signedIn(); Object.assign(s, { status: 'signedOut', me: null });
  await show(<OwnerApp s={s} nav={newNav('/login')} />); await settle();
  expect(['English', 'हिन्दी', 'मराठी'].map(has)).toEqual([true, true, true]);
  await tap('lang-mr');
  expect(has(TEXTS.mr.roleOwner)).toBe(true);
});
test('on a computer the language is in the menu behind the name and in Settings', async () => {
  await open('/settings', 1280);
  await tap('lang-hi');
  expect(has(TEXTS.hi.navSettings)).toBe(true);
  await act(async () => lang.set('en', false)); await settle();
});
test('Settings: the language of all messages is saved on its own', async () => {
  await open('/settings', 1280);
  await tap('message-mr');
  expect(sentTo('/settings/message-language')).toEqual({ language: 'mr' });
  expect(counts.texts('+919822010000').save).toBe(TEXTS.mr.save); // used by the next WhatsApp message
});
test('WhatsApp messages go in the tenant\'s language, not in the owner\'s', async () => {
  await open('/late');
  counts.language = 'mr'; counts.languages = {};
  await tapText(t.whatsappWord);
  expect(whatsapp()).toMatch(/नमस्कार .* बाकी आहेत/);
  const phone = /wa\.me\/(\d+)/.exec(whatsapp())![1];
  counts.languages = { ['+' + phone]: 'hi' };
  await tapText(t.whatsappWord);
  expect(whatsapp()).toMatch(/नमस्ते .* बाकी हैं/);
  expect(has(t.lateRent)).toBe(true); // the page stays English
});
test('the login details go in the language chosen for the tenant', async () => {
  size(360); await show(<></>);
  void showInvited({ name: 'Ravi', phone: '+919812300001', language: 'hi', invite: { appUrl: 'https://x.test', password: 'AB12' } }); await settle();
  await tapText(t.shareWhatsapp);
  expect(whatsapp()).toMatch(/नमस्ते Ravi.*\nलॉगिन ID: 9812300001\nपासवर्ड: AB12/);
});
test('Add tenant: the language of messages is optional and is sent only when chosen', async () => {
  const flats = [{ id: 'f1', number: '101', status: 'VACANT', properties: { name: 'Home' }, blocks: null }], add = async (language?: string) => {
    size(1280); await show(<></>);
    void tenantForm({ flats, occupantsOf: async () => [], flatId: 'f1' }); await settle();
    await type('name', 'Ravi Kumar'); await type('phone', '9812300001'); await type('rent', '9000');
    if (language) { await tap('language'); await tapText(language); }
    await tapText(t.save);
    return sentTo('/occupants/onboard');
  };
  expect(await add('मराठी')).toMatchObject({ name: 'Ravi Kumar', messageLanguage: 'mr' });
  expect(await add()).not.toHaveProperty('messageLanguage');
});
test('a notice is translated into the form; nothing is sent until Publish', async () => {
  await open('/notices', 1280); await tapText(t.newNotice);
  expect(screen.queryByTestId('translate-hi')).toBeNull(); // nothing to translate yet
  await type('title', 'Water'); await type('message', 'No water tomorrow');
  await tap('translate-hi');
  expect(sentTo('/notices/translate')).toEqual({ title: 'Water', body: 'No water tomorrow', to: 'hi' });
  expect(screen.getByTestId('message').props.value).toMatch(/पानी/);
  expect(demo.sent.some((x) => x.path === '/notices')).toBe(false);
});
test('the buttons of a form are in the chosen language', async () => {
  lang.set('mr', false); await open('/notices', 360); await tapText(t.newNotice);
  expect(screen.queryAllByText(TEXTS.mr.cancel)).toHaveLength(1); expect(screen.queryAllByText('Cancel')).toHaveLength(0);
  lang.set('en', false);
});
