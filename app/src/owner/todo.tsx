// P1-RPT-06 "To do today": what waits for the owner, in one short list; each line opens the page where it is done.
import React from 'react';
import { View } from 'react-native';
import { inr, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { prefs } from '../core/prefs';
import { Store, use } from '../core/store';
import { Card, Chip, Row, T } from '../ui/base';
import { Art } from '../ui/art';
import { Ic } from '../ui/icons';
import { C } from '../ui/theme';
import { Go, t, useOwner } from './ui';

/** Flats whose tenant was called or messaged about late rent today, on this phone; tomorrow the list starts again. */
class Reminded extends Store {
  private day = ''; private flats: string[] = [];
  constructor() { super(); void this.load(); }
  async load() { const [day = '', ...flats] = ((await prefs.get('reminded')) ?? '').split(','); if (day === today() && this.day !== day) { this.day = day; this.flats = flats; this.changed(); } }
  has(flat: string) { return this.day === today() && this.flats.includes(flat); }
  add(flat: string) {
    if (this.has(flat)) return;
    this.flats = [...(this.day === today() ? this.flats : []), flat]; this.day = today();
    void prefs.set('reminded', [this.day, ...this.flats].join(',')); this.changed();
  }
  reset() { this.day = ''; this.flats = []; }
}
export const reminded = new Reminded();

/** `d` = the dashboard's numbers; `at` keeps the chosen property on the pages that can filter. */
export function TodoCard({ d, at = '' }: { d: Rec; at?: string }) {
  const { nav } = useOwner(), seen = use(reminded), todo = d.todo ?? {}, late: string[] = todo.late ?? [], left = late.filter((f) => !seen.has(f)).length;
  const open = Object.values(d.openComplaints ?? {}).reduce((a: number, b) => a + num(b), 0), go = (to: string) => () => nav.push(to);
  // a tenant may have paid already: look at the screenshots before reminding anybody
  const list: [number, string, string, string | undefined, string][] = ([
    [num(todo.approve), 'receipt_long_outlined', t.todoApprove(num(todo.approve)), t.todoApproveHelp, '/payments?approve=1'],
    [left, 'chat_outlined', t.todoRemind(left), t.todoLateAmount(inr(d.overdue)), '/late?' + at],
    [open, 'build_outlined', t.todoComplaints(open), undefined, '/complaints'],
    [num(todo.meters), 'bolt', t.todoMeters(num(todo.meters)), undefined, '/meters'],
    [num(d.leasesEnding30), 'event_outlined', t.todoLeases(num(d.leasesEnding30)), t.todoLeasesHelp, '/leases-ending?' + at],
  ] as [number, string, string, string | undefined, string][]).filter(([n]) => n > 0);
  const line = <View style={{ height: 1, backgroundColor: C.divider }} />;
  return (
    <Card pad={0} style={{ overflow: 'hidden' }}>
      <Row gap={8} style={{ paddingHorizontal: 14, paddingTop: 14, paddingBottom: 10 }}><T s={16} w={600} h style={{ flex: 1 }}>{t.todoTitle}</T>{list.length > 0 && <Chip label={String(list.length)} t="primary" />}</Row>
      {!list.length && <Row gap={12} style={{ paddingHorizontal: 14, paddingBottom: 14 }}><Art pic="paid" size={72} /><T s={16} w={600} c={C.success} style={{ flex: 1 }}>{t.todoDone}</T></Row>}
      {list.map(([n, icon, label, sub, to]) => <View key={to} testID={'todo' + to.split('?')[0]}>{line}<Go icon={icon} label={label} sub={sub} onPress={go(to)} /></View>)}
      {late.length > left && <>{line}<Go icon="check" label={t.todoReminded(late.length - left)} sub={left ? undefined : t.todoLateAmount(inr(d.overdue))} onPress={go('/late?' + at)} /></>}
    </Card>
  );
}
/** On the card of a late tenant. */
export const RemindedToday = () => <Row gap={6}><Ic n="check" size={16} color={C.success} /><T s={13} w={600} c={C.success}>{t.remindedToday}</T></Row>;
