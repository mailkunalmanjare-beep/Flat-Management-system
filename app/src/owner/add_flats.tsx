// Port of admin_web/lib/screens/add_flats_dialog.dart (P1-PROP-09): every flat of a block in one form.
import React, { useEffect, useState } from 'react';
import { View } from 'react-native';
import type { Rec } from '../core/money';
import { Btn, Card, ChoiceChip, Col, IconBtn, Line, Row, T } from '../ui/base';
import { Input, Select } from '../ui/form';
import { Dialog } from '../ui/overlay';
import { C, R, usePhone } from '../ui/theme';
import { floorLabel, typeLabel, type Flat } from './building';
import { Filter, t } from './ui';

/** Types offered here, in numbering order. */
const TYPES = ['1RK', '1BHK', '2BHK', '3BHK', '4BHK', 'SHOP'];
const MAX_FLATS = 300, MAX_FLOORS = 60, NEW = '+'; // the server takes 300 flats at once
export type NewFlat = { number: string; floor: number; type: string };
/** The flats to create: floor × 100 + position (ground = 001), skipping numbers already used in the block. `counts` = floor → how many of each type. */
export function planFlats(counts: Record<number, number[]>, taken: Set<string>): NewFlat[] {
  return Object.keys(counts).map(Number).sort((a, b) => a - b).flatMap((floor) => {
    let n = 0;
    const next = (): string => { const x = String(floor * 100 + ++n).padStart(3, '0'); return taken.has(x) ? next() : x; };
    return TYPES.flatMap((type, i) => Array.from({ length: counts[floor][i] }, () => ({ number: next(), floor, type })));
  });
}

type Props = { propertyName: string; blocks: Rec[]; /** The property's flats: their numbers are skipped. */ flats: Flat[]; blockId?: string | null; planRoom: () => Promise<{ used: number; max: number | null }>; save: (b: { blockId: string | null; newBlockName: string | null; flats: NewFlat[] }) => Promise<unknown>; close: (v?: 'saved' | 'single') => void };
/** Closes with 'saved', 'single' (add one flat instead) or nothing. */
export function AddFlats({ propertyName, blocks, flats: had, blockId = null, planRoom, save, close }: Props) {
  const phone = usePhone(), [block, setBlock] = useState<string | null>(blockId), [name, setName] = useState(''), [floorsText, setFloorsText] = useState(''), [ground, setGround] = useState(false);
  const [each, setEach] = useState(TYPES.map(() => 0)), [own, setOwn] = useState<Record<number, number[]>>({}), [editing, setEditing] = useState<number | null>(null), [room, setRoom] = useState<{ used: number; max: number | null } | null>(null);
  useEffect(() => { planRoom().then(setRoom, () => {}); }, []); // eslint-disable-line react-hooks/exhaustive-deps -- only the early warning needs it; the server checks the limit
  const floors = Math.min(MAX_FLOORS, +floorsText || 0), shown = [...Array.from({ length: floors }, (_, i) => floors - i), ...(ground ? [0] : [])];
  // numbers used in the chosen block; a typed name of an existing block means that block
  const id = block === NEW ? blocks.find((b) => b.name === name.trim())?.id : block, taken = new Set(id === undefined ? [] : had.filter((f) => f.block_id === id).map((f) => f.number));
  const flats = planFlats(Object.fromEntries(shown.map((f) => [f, own[f] ?? each])), taken), count = flats.length;
  const overPlan = room?.max != null && room.used + count > room.max, tooMany = count > MAX_FLATS, ok = count > 0 && !tooMany && !overPlan && (block !== NEW || !!name.trim());
  const drop = (gone: (f: number) => boolean) => { setOwn((o) => Object.fromEntries(Object.entries(o).filter(([f]) => !gone(+f)))); setEditing((e) => (e != null && gone(e) ? null : e)); };
  const create = async () => { await save({ blockId: block === NEW ? null : block, newBlockName: block === NEW ? name.trim() : null, flats }); close('saved'); };
  const line = (floor: number) => {
    const mine = flats.filter((f) => f.floor === floor), open = editing === floor, label = floorLabel(floor);
    return (
      <View key={floor}>
        <Line />
        <Row style={{ paddingVertical: 6 }}>
          <View style={{ width: 72 }}><T s={13} w={500} c={C.textSecondary}>{label}</T></View>
          <Row wrap flex gap={6}>{mine.length ? mine.map((f) => <View key={f.number} style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: R.sm, backgroundColor: C.primarySoft }}><T s={12} w={600} c={C.primary}>{f.number}</T></View>) : <T c={C.textMuted}>—</T>}</Row>
          {own[floor] && <T s={12} c={C.warning} style={{ marginLeft: 8 }}>{t.ownLayout}</T>}
          <IconBtn testID={'edit' + floor} n={open ? 'expand_less' : 'edit_outlined'} size={18} label={t.editFloor(label)} onPress={() => { setEditing(open ? null : floor); if (!open) setOwn((o) => ({ ...o, [floor]: o[floor] ?? [...each] })); }} />
        </Row>
        {open && own[floor] && (
          <View style={{ paddingLeft: phone ? 0 : 72, paddingBottom: 10, alignItems: 'flex-start' }}>
            <Steppers row={own[floor]} scope={label} set={(r) => setOwn((o) => ({ ...o, [floor]: r }))} />
            <Btn kind="text" icon="restart_alt" label={t.sameAsOtherFloors} onPress={() => drop((f) => f === floor)} />
          </View>
        )}
      </View>
    );
  };
  return (
    <Dialog title={`${t.addFlats} · ${propertyName}`} width={760} close={() => close()} actions={[{ label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.addOneFlat, kind: 'text', onPress: () => close('single') }, { label: t.createFlats(count), disabled: !ok, onPress: create }]}>
      <Col gap={22}>
        <Row wrap gap={14} style={{ paddingTop: 4 }}>
          <Filter w={220}><Select label={t.block} value={block} onChange={setBlock} options={[{ value: null, label: t.noBlock }, ...blocks.map((b) => ({ value: b.id, label: b.name })), { value: NEW, label: t.newBlock }]} /></Filter>
          {block === NEW && <Filter w={220}><Input testID="newBlock" label={t.blockName} value={name} onChange={setName} maxLength={40} autoFocus /></Filter>}
          <Filter w={170}><Input testID="floors" label={t.howManyFloors} inputMode="numeric" maxLength={2} value={floorsText} onChange={(v) => { const d = v.replace(/\D/g, ''); setFloorsText(d); drop((f) => f > Math.min(MAX_FLOORS, +d || 0)); }} /></Filter>
          <View accessible={false} style={{ alignSelf: 'center' }}><Ground on={ground} set={(v) => { setGround(v); if (!v) drop((f) => f === 0); }} /></View>
        </Row>
        <Col gap={10}><View><T w={600}>{t.flatsOnEachFloor}</T><T s={13} c={C.textMuted}>{t.flatsOnEachFloorHelp}</T></View><Steppers row={each} set={setEach} scope={t.flatsOnEachFloor} /></Col>
        {/* the building as it will be; the pencil gives one floor its own layout */}
        <Card pad={14} gap={8}><T w={600}>{t.previewFlats(count)}</T>{!shown.length || (!count && !Object.keys(own).length) ? <T s={13} c={C.textMuted}>{t.addFlatsEmpty}</T> : <View>{shown.map(line)}</View>}</Card>
        {(tooMany || overPlan || (taken.size > 0 && count > 0)) && (
          <Col gap={4}>{taken.size > 0 && count > 0 && <T s={13} c={C.textSecondary}>{t.usedNumbersSkipped}</T>}{tooMany && <T s={13} c={C.danger}>{t.maxFlatsAtOnce(MAX_FLATS)}</T>}{overPlan && <T s={13} c={C.danger}>{t.planLimitWarning(room!.used + count, room!.max)}</T>}</Col>
        )}
      </Col>
    </Dialog>
  );
}
const Ground = ({ on, set }: { on: boolean; set: (v: boolean) => void }) => <ChoiceChip label={t.hasGroundFloor} on={on} onPress={() => set(!on)} />;
/** One stepper per flat type. `scope` names the floor(s) for screen readers. */
function Steppers({ row, set, scope }: { row: number[]; set: (r: number[]) => void; scope: string }) {
  const phone = usePhone(), full = row.reduce((a, b) => a + b) >= 50, add = (i: number, d: number) => set(row.map((v, k) => (k === i ? v + d : v)));
  return (
    <Row wrap gap={8}>
      {row.map((v, i) => {
        const name = typeLabel(TYPES[i]), on = v > 0;
        return (
          <View key={i} style={{ width: phone ? 130 : 116, paddingTop: 6, alignItems: 'center', borderRadius: R.md, borderWidth: 1, borderColor: on ? C.primary : C.border, backgroundColor: on ? C.primarySoft : undefined }}>
            <T s={13} w={600}>{name}</T>
            <Row><IconBtn n="remove" size={18} label={t.fewerOf(name, scope)} disabled={!on} onPress={() => add(i, -1)} /><View style={{ width: 24 }}><T center w={600} c={on ? C.primary : C.textMuted}>{v}</T></View><IconBtn n="add" size={18} label={t.moreOf(name, scope)} disabled={full} onPress={() => add(i, 1)} /></Row>
          </View>
        );
      })}
    </Row>
  );
}
