// The app opens with the pages of the last visit and refreshes them behind it (ADR-052); small icon file.
import AsyncStorage from '@react-native-async-storage/async-storage';
import fs from 'node:fs';
import path from 'node:path';
import { pageCache } from '../src/core/cache';
import { api, AppSession, db } from '../src/core/session';
import { TenantSession } from '../src/tenant/session';
import { demo } from '../src/demo/server';
import full from '@expo/vector-icons/build/vendor/react-native-vector-icons/glyphmaps/MaterialIcons.json';
import small from '../assets/icons.json';
import { signedIn } from './kit';

const wait = (ms = 30) => new Promise((r) => setTimeout(r, ms));
/** What a new visit finds: the memory is empty, the storage is not. */
const reopen = async () => { await pageCache.save(); pageCache.forget(); };
const never = () => { let go = () => {}; const gate = new Promise<void>((r) => (go = r)); return { gate, go }; };
beforeEach(async () => { await AsyncStorage.clear(); pageCache.clear(); await wait(); });

test('a second visit is ready before the server answers, then takes the new answer', async () => {
  await signedIn(); await reopen();
  const { gate, go } = never(), get = jest.spyOn(api, 'get').mockImplementation(async () => { await gate; return { onboarded: true, role: 'OWNER_ADMIN', name: 'New name' }; });
  const s = new AppSession(); void s.reload(); await wait(60);
  expect(s.status).toBe('ready');
  expect(s.me?.name).toBeTruthy();
  go(); await wait();
  expect(s.me?.name).toBe('New name');
  get.mockRestore();
});
test('a blocked login does not keep the saved pages', async () => {
  await signedIn(); pageCache.set('flats', [1]); await reopen();
  const { ApiFailure } = require('../src/core/api');
  const get = jest.spyOn(api, 'get').mockRejectedValue(new ApiFailure('ACCOUNT_DISABLED', 'This login is disabled.'));
  const s = new AppSession(); await s.reload(); await wait();
  expect(s.status).toBe('loading'); expect(s.me).toBeNull(); expect(pageCache.get('flats')).toBeUndefined();
  expect(await AsyncStorage.getItem('pages')).toBeNull();
  get.mockRestore();
});
test('sign-out empties the saved pages', async () => {
  const s = await signedIn(); pageCache.set('flats', [1]); await pageCache.save();
  expect(await AsyncStorage.getItem('pages')).toContain('flats');
  await s.signOut(); await wait(60);
  expect(await AsyncStorage.getItem('pages')).toBeNull();
});
test('another person never sees the saved pages', async () => {
  await pageCache.open('asha'); pageCache.set('flats', [1]); await reopen();
  await pageCache.open('ravi');
  expect(pageCache.get('flats')).toBeUndefined();
  expect(await AsyncStorage.getItem('pages')).toBeNull();
});
test('old copies, copies of another version and things that are not plain data are left out', async () => {
  const put = (more: object) => AsyncStorage.setItem('pages', JSON.stringify({ who: 'asha', build: '', at: Date.now(), list: [['me', { a: 1 }], ['flats', [1]]], ...more }));
  await put({}); await pageCache.open('asha'); expect(pageCache.get('flats')).toEqual([1]);
  pageCache.forget(); await put({ build: 'older' }); await pageCache.open('asha');
  expect([pageCache.get('me'), pageCache.get('flats')]).toEqual([{ a: 1 }, undefined]);
  pageCache.forget(); await put({ at: Date.now() - 8 * 86400000 }); await pageCache.open('asha'); expect(pageCache.get('me')).toBeUndefined();
  pageCache.forget(); await AsyncStorage.setItem('pages', '{broken'); await pageCache.open('asha'); expect(pageCache.get('me')).toBeUndefined();
  pageCache.set('a', { s: new Set([1]) }); pageCache.set('b', { s: [1] }); pageCache.set('big', 'x'.repeat(400000)); await reopen();
  await pageCache.open('asha');
  expect([pageCache.get('a'), pageCache.get('b'), pageCache.get('big')]).toEqual([undefined, { s: [1] }, undefined]);
});
test('settings forms and the operator’s pages are never saved on the device', async () => {
  await pageCache.open('asha'); pageCache.set('settings', { dueDay: 1 }); pageCache.set('razorpay', {}); pageCache.set('flats', [1]); await pageCache.save();
  expect(JSON.parse((await AsyncStorage.getItem('pages'))!).list).toEqual([['flats', [1]]]);
  pageCache.set('me', { role: 'SUPER_ADMIN' }); await pageCache.save();
  expect(JSON.parse((await AsyncStorage.getItem('pages'))!).list).toEqual([['me', { role: 'SUPER_ADMIN' }]]);
});
test('a tenant sees their flat at once on the second visit', async () => {
  demo.who = 'tenant';
  try {
    const app = await signedIn(), first = new TenantSession(app); await wait(100);
    expect(first.status).toBe('ready'); first.dispose(); await reopen();
    const { gate, go } = never(), post = jest.spyOn(api, 'post').mockImplementation(async () => { await gate; return {}; });
    const s = new TenantSession(new AppSession()); await wait(100);
    expect(s.status).toBe('ready'); expect(s.flatId).toBe(first.flatId);
    go(); await wait(); s.dispose(); post.mockRestore();
  } finally { demo.who = 'owner'; }
});
test('the small icon file has every icon the screens use', () => {
  const src = path.join(__dirname, '../src'), missing = new Set<string>(), map = full as Record<string, number>;
  for (const f of fs.readdirSync(src, { recursive: true }) as string[]) {
    if (!/\.tsx?$/.test(f) || /l10n|demo/.test(f)) continue;
    for (const [, n] of fs.readFileSync(path.join(src, f), 'utf8').matchAll(/['"]([a-z][a-z0-9_-]+)['"]/g)) {
      const a = n.replace(/_/g, '-'), b = a.replace(/-(outlined|rounded)$/, ''), hit = [a, b + '-outline', b].find((x) => x in map);
      if (hit && (small as Record<string, number>)[hit] !== map[hit]) missing.add(hit);
    }
  }
  expect([...missing]).toEqual([]); // python scripts/make-fonts.py
});
