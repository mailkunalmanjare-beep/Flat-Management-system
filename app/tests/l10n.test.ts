import owner, { TEXTS } from '../src/l10n/owner';
import { en, hi, mr } from '../src/l10n/tenant';

test('plurals, choices and placeholders work like the ARB files', () => {
  expect([owner.ageDays(0), owner.ageDays(1), owner.ageDays(5)]).toEqual(['Today', '1 day', '5 days']);
  expect([owner.enumLabel('PARTIAL'), owner.enumLabel('NEW_ONE')]).toEqual(['Partly paid', 'NEW_ONE']);
  expect(owner.blockSummary(1, 1, 0)).toBe('1 flat · 1 occupied · 0 vacant');
  expect(owner.deleteAllFlatsConfirm(3)).toBe('Delete all 3 flats? Their bills and history are kept.');
  expect(owner.leaseRequestLine('VACATE', '01 Jan 2027')).toBe('Move out on 01 Jan 2027');
});
test('every language has every text, of the same kind', () => {
  const k = Object.keys(en).sort();
  expect(k.length).toBe(441);
  for (const l of [hi, mr] as any[]) {
    expect(Object.keys(l).sort()).toEqual(k);
    for (const x of k) expect([x, typeof l[x], Object.keys(l[x]).length > 0 || l[x].length > 0]).toEqual([x, typeof (en as any)[x], true]);
  }
});
test('the owner app has every text in every language, with the same placeholders', () => {
  const k = Object.keys(owner).sort(), en = TEXTS.en as any;
  expect(k.length).toBe(860);
  // what a text makes of its arguments: every name, amount and date given to it must come out again
  const used = (f: any) => { const a = Array.from({ length: f.length }, (_, i) => `<${i}>`), s = String(f(...a)); return a.filter((x) => s.includes(x)).join(); };
  for (const l of [TEXTS.hi, TEXTS.mr] as any[]) {
    expect(Object.keys(l).sort()).toEqual(k);
    for (const x of k) {
      expect([x, typeof l[x], typeof l[x] === 'string' && !l[x].trim()]).toEqual([x, typeof en[x], false]);
      if (typeof en[x] === 'function') expect([x, used(l[x])]).toEqual([x, used(en[x])]);
    }
  }
});
test('choices (states, documents, agreement fields) are translated too', () => {
  const src = require('fs').readFileSync(require('path').join(__dirname, '../src/l10n/owner.ts'), 'utf8');
  for (const name of ['enumLabel', 'reportName', 'inviteState', 'policeAppStatus', 'agr']) {
    const body = new RegExp(`${name}: \\(.*?\\) => pick\\(\\{(.*)\\}`).exec(src)![1], keys = [...body.matchAll(/(\w+): `/g)].map((m) => m[1]);
    expect(keys.length).toBeGreaterThan(2);
    for (const l of [TEXTS.hi, TEXTS.mr] as any[]) for (const x of keys) expect([name, x, l[name](x) === x && !/^(SMS|UPI)$/.test(x)]).toEqual([name, x, false]);
  }
});
