import owner from '../src/l10n/owner';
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
  expect(Object.keys(owner).length).toBe(768);
});
