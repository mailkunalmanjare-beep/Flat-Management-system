// The flats on a phone: how many are full, empty or unpaid, then one short line for each flat with the one thing to do next.
import React, { useState } from 'react';
import { Pressable, View } from 'react-native';
import { inr } from '../core/format';
import type { Rec } from '../core/money';
import { Btn, Card, Col, EmptyState, Row, T } from '../ui/base';
import { Input } from '../ui/form';
import { Ic } from '../ui/icons';
import { usePage } from '../ui/routes';
import { C, R, type Tone, tone } from '../ui/theme';
import { occupantDialog } from './occupant_dialogs';
import { flatLabel, Page, t, useOwner } from './ui';

type Show = 'all' | 'full' | 'empty' | 'due';
const SHOW: Record<Show, (x: Rec) => boolean> = { all: () => true, full: (x) => x.status === 'OCCUPIED', empty: (x) => x.status === 'VACANT' && !x.leaseMissing, due: (x) => x.due > 0 };
/** Colour, picture and words together: nobody has to know what a colour means. */
function look(x: Rec): [Tone, icon: string, words: string] {
  if (x.leaseMissing) return ['warning', 'error_outline', t.rentNotSet];
  if (x.status === 'MAINTENANCE') return ['warning', 'build_outlined', t.underRepair];
  if (x.due > 0) return [x.overdue > 0 ? 'danger' : 'warning', 'currency_rupee', t.toPayAmount(inr(x.due))];
  return x.status === 'VACANT' ? ['neutral', 'meeting_room_outlined', t.emptyFlat] : ['success', 'check', t.duePaid];
}
const order = (a: Rec, b: Rec) => String(a.number).localeCompare(String(b.number), undefined, { numeric: true });

export function PhoneFlats({ all, reload, add }: { all: Rec[]; reload: () => Promise<void>; add: () => void }) {
  const { nav } = useOwner(), { query } = usePage(), [show, setShow] = useState<Show>(query.show && Object.hasOwn(SHOW, query.show) ? (query.show as Show) : 'all'), [find, setFind] = useState('');
  if (!all.length) return <Page><EmptyState icon="door_front_door_outlined" message={t.noFlatsYet} action={t.addFlats} onAction={add} /></Page>;
  const word = find.trim().toLowerCase(), list = all.filter((x) => SHOW[show](x) && (!word || `${flatLabel(x)} ${x.properties?.name} ${x.occupant ?? ''}`.toLowerCase().includes(word))).sort(order);
  const group = (x: Rec) => [x.properties?.name, x.blocks?.name].filter(Boolean).join(' · '), groups = [...new Set(list.map(group))].sort();
  const box = (id: Show, label: string) => {
    const on = show === id;
    return (
      <Pressable key={id} testID={'show-' + id} role="button" aria-selected={on} onPress={() => setShow(id)} style={{ flex: 1, minHeight: 68, alignItems: 'center', justifyContent: 'center', borderRadius: R.md, borderWidth: 1, borderColor: on ? C.navy : C.border, backgroundColor: on ? C.navy : C.surface }}>
        <T s={20} w={600} lh={1.3} c={on ? '#fff' : undefined}>{all.filter(SHOW[id]).length}</T><T s={12} c={on ? '#fff' : C.textSecondary} max={1}>{label}</T>
      </Pressable>
    );
  };
  return (
    <Page gap={14}>
      <Row gap={8}>{box('all', t.all)}{box('full', t.fullFlats)}{box('empty', t.emptyFlat)}{box('due', t.toPay)}</Row>
      {all.length > 8 && <Input testID="find" value={find} onChange={setFind} placeholder={t.findFlatHint} />}
      {!list.length && <EmptyState icon="check" art={null} message={t.nothingHere} />}
      {groups.map((g) => (
        <Col key={g} gap={8}>
          <T w={600} h>{g}</T>
          <Card pad={0} style={{ overflow: 'hidden' }}>{list.filter((x) => group(x) === g).map((x, i) => {
            const [tn, icon, words] = look(x), [fg, bg] = tone[tn], act = x.leaseMissing ? t.addRent : x.status === 'VACANT' ? t.addTenant : null;
            return (
              <Row key={x.id} gap={8} style={{ borderTopWidth: i ? 1 : 0, borderColor: C.divider, paddingRight: 12 }}>
                <Pressable role="button" aria-label={`${t.flatNo(x.number)}, ${x.tenant ?? ''} ${words}`} onPress={() => nav.push('/flats/' + x.id)} style={({ pressed }) => ({ flex: 1, minWidth: 0, minHeight: 70, flexDirection: 'row', alignItems: 'center', gap: 12, paddingLeft: 14, paddingVertical: 10, opacity: pressed ? 0.7 : 1 })}>
                  <View style={{ minWidth: 56, maxWidth: 74, height: 46, paddingHorizontal: 6, borderRadius: R.sm, alignItems: 'center', justifyContent: 'center', backgroundColor: bg }}><T s={x.number.length > 6 ? 11 : 16} lh={1.3} w={600} c={fg} max={2} center>{x.number}</T></View>
                  <Col flex>{!!x.tenant && <T w={500} max={1}>{x.tenant}</T>}<Row gap={4}><Ic n={icon} size={15} color={fg} /><T s={13} w={500} c={fg} style={{ flexShrink: 1 }}>{words}</T></Row></Col>
                </Pressable>
                {act ? <Btn small label={act} onPress={async () => { if (await occupantDialog({ flatId: x.id, easy: true })) await reload(); }} /> : <Ic n="chevron_right" color={C.textMuted} />}
              </Row>
            );
          })}</Card>
        </Col>
      ))}
    </Page>
  );
}
