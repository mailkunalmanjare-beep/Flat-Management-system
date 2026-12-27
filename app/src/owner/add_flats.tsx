// P1-PROP-09: a building in three questions (floors, flats on each, type), drawn while you answer; tap a flat to change it. Also adds floors on top.
import React, { useEffect, useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { Btn, Card, ChoiceChip, Col, IconBtn, Line, Row, T } from '../ui/base';
import { Input } from '../ui/form';
import { Ic } from '../ui/icons';
import { Dialog } from '../ui/overlay';
import { Steps } from '../ui/steps';
import { C, R, usePhone } from '../ui/theme';
import { byNumber, floorLabel, typeLabel, type Flat } from './building';
import { Filter, t } from './ui';

const TYPES = ['ROOM', '1RK', '1BHK', '2BHK', '3BHK', '4BHK', 'SHOP', 'OFFICE'];
const MAX_FLATS = 300, MAX_FLOORS = 60, MAX_EACH = 30; // the server takes 300 flats at once
const NUMBER = /^[A-Za-z0-9/ -]{1,20}$/; // as on the server
export type NewFlat = { number: string; floor: number; type: string };
/** A flat before it exists. `number` only when the owner typed one. */
type Slot = { type: string; number?: string };
/** `per` 100: 301 is on floor 3. 10: 31 is on floor 3. 0: one running count, from `start`. `letters`: each type has its own letter and count (S101, D101). */
type Numbering = { prefix: string; per: number; start?: number; letters?: Record<string, string> };
/** What many owners write on the door; every letter can be changed. */
const LETTERS: Record<string, string> = { ROOM: 'S', '1RK': 'D' };

/** The way a building's flats are numbered, so new ones continue it. */
export function numberingOf(flats: Flat[]): Numbering {
  const parts = flats.flatMap((f) => { const m = /^(.*?)(\d+)$/.exec(f.number); return m && f.floor != null ? [{ floor: f.floor, prefix: m[1], n: +m[2], digits: m[2].length, type: f.type }] : []; });
  if (!parts.length) return { prefix: '', per: 100 };
  const top = parts.reduce((a, b) => (b.floor >= a.floor ? b : a));
  // On the ground 001 shows the floor; 1, 2, 3 is a plain count unless a floor above says otherwise.
  const upper = parts.some((p) => p.floor > 0), shows = (p: (typeof parts)[number], k: number) => Math.floor(p.n / k) === p.floor && (p.floor > 0 || (k === 100 ? p.digits > 2 : upper));
  const per = [100, 10].find((k) => parts.filter((p) => shows(p, k)).length * 2 > parts.length) ?? 0;
  const letters = Object.fromEntries(parts.map((p) => [p.type, p.prefix])), each = parts.every((p) => letters[p.type] === p.prefix) && new Set(Object.values(letters)).size > 1;
  return { prefix: top.prefix, per, ...(each ? { letters } : {}) };
}
/** The flats to create, lowest floor first. Numbers in `taken` are skipped. */
export function planFlats(floors: Record<number, Slot[]>, taken: string[], { prefix, per, start = 1, letters }: Numbering = { prefix: '', per: 100 }): NewFlat[] {
  const clean = (s: string) => s.trim().toUpperCase(), used = new Set([...taken, ...Object.values(floors).flat().map((s) => s.number ?? '')].map(clean));
  const letterOf = (type: string) => (letters ? letters[type] ?? '' : prefix).toUpperCase();
  const highest = (p: string) => Math.max(start - 1, ...taken.map((x) => { const m = /^(.*?)(\d+)$/.exec(clean(x)); return m && m[1] === p ? +m[2] : 0; }));
  let last: Record<string, number> = {}; // the last number of each letter
  return Object.keys(floors).map(Number).sort((a, b) => a - b).flatMap((floor) => {
    if (per) last = {};
    return floors[floor].map((s) => {
      const p = letterOf(s.type), next = (): string => { const n = (last[p] = (last[p] ?? (per ? floor * per : highest(p))) + 1); return clean(p + (per === 100 ? String(n).padStart(3, '0') : n)); };
      let number = next();
      if (s.number !== undefined) number = clean(s.number); else while (used.has(number)) number = next();
      used.add(number);
      return { number, floor, type: s.type };
    });
  });
}
/** Longer or shorter; new flats are like the last one. */
const resize = (l: Slot[], n: number): Slot[] => (n <= l.length ? l.slice(0, n) : [...l, ...Array.from({ length: n - l.length }, () => ({ type: l[l.length - 1]?.type ?? '2BHK' }))]);

type Props = {
  title: string; /** new = a property's first building, wing = one more, floor = floors on top of `had`. */ mode: 'new' | 'wing' | 'floor';
  /** The building's flats (none when it is new). */ had: Flat[]; /** Names already used. */ wings: string[];
  planRoom: () => Promise<{ used: number; max: number | null }>; save: (b: { newBlockName: string | null; flats: NewFlat[] }) => Promise<unknown>; close: (v?: 'saved' | 'excel') => void;
};
/** Closes with 'saved', 'excel' (import a list instead) or nothing. */
export function AddFlats({ title, mode, had, wings, planRoom, save, close }: Props) {
  const phone = usePhone(), top = Math.max(0, ...had.map((f) => f.floor ?? 0)), below = top > 0 ? had.filter((f) => f.floor === top).sort(byNumber) : [], hasGround = had.some((f) => f.floor === 0);
  const [floors, setFloorCount] = useState(had.length ? 1 : 3), [ground, setGround] = useState<'none' | 'flats' | 'shops'>('none'), [numbering, setNumbering] = useState(() => numberingOf(had));
  const [kind, setKind] = useState<'none' | 'one' | 'types'>(numbering.letters ? 'types' : numbering.prefix ? 'one' : 'none');
  /** The usual floor, and the floors that differ from it. */
  const [each, setEach] = useState<Slot[]>(() => (below.length ? below.map((f) => ({ type: f.type })) : resize([], 2))), [own, setOwn] = useState<Record<number, Slot[]>>({});
  const [picked, setPicked] = useState<{ floor: number; at: number } | null>(null), [alone, setAlone] = useState(false), [named, setNamed] = useState(mode === 'wing'), [wing, setWing] = useState('');
  const [room, setRoom] = useState<{ used: number; max: number | null } | null>(null);
  useEffect(() => { planRoom().then(setRoom, () => {}); }, []); // eslint-disable-line react-hooks/exhaustive-deps -- only the early warning needs it; the server checks the limit

  const shown = [...Array.from({ length: floors }, (_, i) => top + floors - i), ...(ground === 'none' ? [] : [0])];
  const slots = (floor: number): Slot[] => own[floor] ?? (floor === 0 && ground === 'shops' ? each.map(() => ({ type: 'SHOP' })) : each);
  const taken = had.map((f) => f.number.toUpperCase()), flats = planFlats(Object.fromEntries(shown.map((f) => [f, slots(f)])), taken, numbering), count = flats.length;
  const numbers = flats.map((f) => f.number), twice = [...new Set(numbers.filter((n, i) => numbers.indexOf(n) !== i || taken.includes(n)))], bad = numbers.some((n) => !NUMBER.test(n));
  const overPlan = room?.max != null && room.used + count > room.max, name = wing.trim(), nameTaken = named && wings.some((w) => w.toLowerCase() === name.toLowerCase());
  const problem = count > MAX_FLATS ? t.maxFlatsAtOnce(MAX_FLATS) : overPlan ? t.planLimitWarning(room!.used + count, room!.max) : twice.length ? t.numbersUsedTwice(twice.join(', ')) : bad ? t.invalidFlatNumber : null;

  const types = TYPES.filter((x) => flats.some((f) => f.type === x)), number = (n: Partial<Numbering>) => setNumbering((o) => ({ ...o, ...n }));
  const sample = (kind === 'types' ? types.map((x) => numbering.letters?.[x]).find(Boolean) ?? '' : numbering.prefix).toUpperCase();
  const pickKind = (k: typeof kind) => { setKind(k); number(k === 'types' ? { letters: numbering.letters ?? LETTERS } : { letters: undefined, prefix: k === 'one' ? numbering.prefix || 'A' : '' }); };
  /** Letters and - only: a digit at the end would run into the number. */
  const letter = (id: string, label: string, value: string, set: (x: string) => void) => <View key={id} style={{ width: 120 }}><Input testID={id} label={label} value={value} onChange={(v) => set(v.replace(/[^A-Za-z/ -]/g, '').toUpperCase())} maxLength={5} autoCapitalize="characters" selectTextOnFocus /></View>;

  /** The same change on every floor above the ground that has its own flats. */
  const ownUpper = (f: (l: Slot[]) => Slot[]) => setOwn((o) => Object.fromEntries(Object.entries(o).map(([k, l]) => [k, +k === 0 ? l : f(l)])));
  const setFloors = (n: number) => { setFloorCount(n); setOwn((o) => Object.fromEntries(Object.entries(o).filter(([f]) => +f <= top + n))); setPicked(null); };
  const setCount = (n: number) => { const d = n - each.length; setEach(resize(each, n)); ownUpper((l) => resize(l, Math.max(0, l.length + d))); setPicked(null); };
  const setAllTypes = (type: string) => { setEach(each.map(() => ({ type }))); ownUpper((l) => l.map((s) => ({ ...s, type }))); };
  /** Changes one flat, or the flat in that place on every floor. `null` removes it. */
  const change = (floor: number, at: number, everywhere: boolean, to: Partial<Slot> | null) => {
    const f = (l: Slot[]) => (to ? l.map((s, i) => (i === at ? { ...s, ...to } : s)) : l.filter((_, i) => i !== at));
    if (everywhere) { setEach(f(each)); ownUpper(f); } else setOwn((o) => ({ ...o, [floor]: f(slots(floor)) }));
    if (!to) setPicked(null);
  };
  const addTo = (floor: number) => setOwn((o) => ({ ...o, [floor]: resize(slots(floor), slots(floor).length + 1) }));
  const create = async () => { await save({ newBlockName: named && name ? name : null, flats }); close('saved'); };

  const line = (floor: number) => {
    const mine = flats.filter((f) => f.floor === floor), label = floorLabel(floor), at = picked?.floor === floor ? picked.at : -1, now = mine[at], choice = floor > 0 && floors > 1 && at < each.length, everywhere = choice && !alone;
    return (
      <View key={floor}>
        <Line />
        <Row top style={{ paddingVertical: 8 }}>
          <View style={{ width: 64, paddingTop: 13 }}><T s={13} w={500} c={C.textSecondary}>{label}</T></View>
          <Row wrap flex gap={6}>
            {mine.map((f, i) => (
              <Pressable key={i} testID={`slot${floor}-${i}`} role="button" aria-label={t.changeFlat(f.number)} aria-expanded={i === at} onPress={() => { setPicked(i === at ? null : { floor, at: i }); setAlone(false); }} style={({ pressed }) => ({ minWidth: 62, minHeight: 46, paddingHorizontal: 10, paddingVertical: 4, alignItems: 'center', justifyContent: 'center', borderRadius: R.sm, borderWidth: 1.5, borderColor: twice.includes(f.number) ? C.danger : i === at ? C.primary : 'transparent', backgroundColor: C.primarySoft, opacity: pressed ? 0.7 : 1 })}>
                <T s={14} w={600} c={C.primary}>{f.number || '—'}</T><T s={11} c={C.textSecondary}>{typeLabel(f.type)}</T>
              </Pressable>
            ))}
            <IconBtn n="add" size={20} color={C.primary} label={t.addFlatOn(label)} disabled={mine.length >= MAX_EACH} onPress={() => addTo(floor)} />
          </Row>
        </Row>
        {now && (
          <Col gap={12} style={{ padding: 14, marginBottom: 10, borderRadius: R.md, borderWidth: 1, borderColor: C.primary }}>
            <Row between><T w={600}>{t.changeFlat(now.number)}</T><IconBtn n="close" size={20} label={t.close} onPress={() => setPicked(null)} /></Row>
            {choice && <Row wrap gap={8}><ChoiceChip label={t.sameOnEveryFloor} on={!alone} onPress={() => setAlone(false)} /><ChoiceChip label={t.onlyThisFlat} on={alone} onPress={() => setAlone(true)} /></Row>}
            <Types value={now.type} onPick={(type) => change(floor, at, everywhere, { type })} id="type" />
            <Row wrap gap={12} between><Filter w={170}><Input testID="slotNumber" label={t.flatNumber} value={slots(floor)[at]?.number ?? now.number} onChange={(number) => change(floor, at, false, { number })} maxLength={20} autoCapitalize="characters" /></Filter><Btn kind="text" danger icon="delete_outline" label={t.remove} onPress={() => change(floor, at, everywhere, null)} /></Row>
          </Col>
        )}
      </View>
    );
  };
  const locked = !count || !!problem || nameTaken || (named && mode === 'wing' && !name);
  const wingName = named && <Input testID="wing" label={t.blockName} placeholder="A" value={wing} onChange={setWing} maxLength={40} autoFocus error={nameTaken ? t.wingExists(name) : null} help={mode === 'new' ? t.wingHelp : undefined} />;
  const floorCount = <Count id="floors" label={mode === 'floor' ? t.howManyFloorsToAdd : t.howManyFloors} help={mode === 'floor' ? undefined : t.aboveGround} value={floors} max={MAX_FLOORS} set={setFloors} big={phone} />;
  const eachCount = <Count id="each" label={t.flatsOnEachFloor} value={each.length} max={MAX_EACH} set={setCount} big={phone} />;
  const typeAsk = <Ask label={t.whatType}><Types value={each.length && each.every((s) => s.type === each[0].type) ? each[0].type : null} onPick={setAllTypes} id="all" /></Ask>;
  const groundAsk = !hasGround && <Ask label={t.onTheGround}><Row wrap gap={8}>{([['none', t.groundEmpty], ['flats', t.navFlats], ['shops', t.shops]] as const).map(([v, label]) => <ChoiceChip key={v} label={label} on={ground === v} onPress={() => { setGround(v); setOwn(({ 0: _, ...o }) => o); setPicked(null); }} />)}</Row></Ask>;
  const numberAsk = (
    <Ask label={phone ? undefined : t.flatNumbers}>
      <Row wrap gap={8}>{([['none', t.noLetter], ['one', t.oneLetter], ['types', t.letterPerType]] as const).map(([k, label]) => <ChoiceChip key={k} label={label} on={kind === k} onPress={() => pickKind(k)} />)}</Row>
      {kind === 'one' && letter('letter', t.letter, numbering.prefix, (prefix) => number({ prefix }))}
      {kind === 'types' && <Row wrap gap={8}>{types.map((x) => letter('letter' + x, typeLabel(x), numbering.letters?.[x] ?? '', (v) => number({ letters: { ...numbering.letters, [x]: v } })))}</Row>}
      <Row wrap gap={8}>{([[100, [101, 102]], [0, [1, 2, 3]]] as const).map(([per, l]) => <ChoiceChip key={per} label={l.map((n) => sample + n).join(', ') + '…'} on={numbering.per === per} onPress={() => number({ per })} />)}</Row>
      {numbering.per === 0 && !had.length && <View style={{ width: 120 }}><Input testID="start" label={t.startFrom} inputMode="numeric" maxLength={4} selectTextOnFocus value={numbering.start === undefined ? '1' : numbering.start ? String(numbering.start) : ''} onChange={(v) => number({ start: +v.replace(/\D/g, '') || 0 })} /></View>}
    </Ask>
  );
  const drawing = (
    <Card pad={14} gap={6}>
      <T w={600}>{mode === 'floor' ? t.newFlats(count) : t.yourBuilding(count)}</T><Row gap={6}><Ic n="touch_app" size={16} color={C.textMuted} /><T s={13} c={C.textMuted} style={{ flexShrink: 1 }}>{t.tapToChange}</T></Row>
      <View>{shown.map(line)}</View>
    </Card>
  );
  const warning = problem && <View role="alert"><T s={13} c={C.danger}>{problem}</T></View>;
  const others = mode === 'new' && <Row wrap>{!named && <Btn kind="text" icon="add" label={t.hasWings} onPress={() => setNamed(true)} />}<Btn kind="text" icon="upload_file" label={t.importFlats} onPress={() => close('excel')} /></Row>;
  if (phone) return (
    <Steps title={title} close={() => close()} done={{ label: t.createFlats(count), off: locked, onPress: create }} steps={[
      { title: mode === 'floor' ? t.howManyFloorsToAdd : t.floorsQuestion, help: mode === 'floor' ? undefined : t.aboveGround, off: nameTaken || (mode === 'wing' && !name), body: <Col gap={22}>{wingName}{floorCount}{groundAsk}{others}</Col> },
      { title: t.roomsQuestion, body: <Col gap={22}>{eachCount}{typeAsk}</Col> },
      { title: t.flatNumbers, body: numberAsk },
      { title: t.checkBuilding, body: <Col gap={14}>{warning}{drawing}</Col> },
    ]} />
  );
  return (
    <Dialog title={title} width={640} close={() => close()} actions={[{ label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.createFlats(count), disabled: locked, onPress: create }]}>
      <Col gap={18}>{wingName}<Col gap={6}>{floorCount}{eachCount}</Col>{typeAsk}{groundAsk}{numberAsk}{drawing}{warning}{others}</Col>
    </Dialog>
  );
}
const Ask = ({ label, children }: { label?: string; children: ReactNode }) => <Col gap={label ? 8 : 16}>{label && <T w={600}>{label}</T>}{children}</Col>;
const Types = ({ value, onPick, id }: { value: string | null; onPick: (x: string) => void; id: string }) => <Row wrap gap={8}>{TYPES.map((x) => <ChoiceChip key={x} testID={id + x} label={typeLabel(x)} on={x === value} onPress={() => onPick(x)} />)}</Row>;
/** A question answered with a number: − and +, or type it. */
function Count({ id, label, help, value, max, set, big }: { id: string; label: string; help?: string; value: number; max: number; set: (n: number) => void; /** Alone under its question on a phone. */ big?: boolean }) {
  const step = (n: number, icon: string, name: string, off: boolean) => <Pressable role="button" aria-label={name} disabled={off} onPress={() => set(value + n)} style={({ pressed }) => ({ width: 60, height: 60, borderRadius: 30, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primarySoft, opacity: off ? 0.4 : pressed ? 0.7 : 1 })}><Ic n={icon} size={30} color={C.primaryDark} /></Pressable>;
  if (big) return (
    <Row gap={20} style={{ justifyContent: 'center' }}>
      {step(-1, 'remove', t.less(label), value < 1)}
      <View style={{ width: 84 }}><Input testID={id} aria-label={label} inputMode="numeric" maxLength={2} selectTextOnFocus value={value ? String(value) : ''} placeholder="0" onChange={(v) => set(Math.min(max, +v.replace(/\D/g, '') || 0))} big /></View>
      {step(1, 'add', t.more(label), value >= max)}
    </Row>
  );
  return (
    <Row gap={10} style={{ minHeight: 54 }}>
      <View style={{ flex: 1 }}><T w={600}>{label}</T>{help && <T s={12} c={C.textMuted}>{help}</T>}</View>
      <Row>
        <IconBtn n="remove" label={t.less(label)} disabled={value < 1} onPress={() => set(value - 1)} />
        <View style={{ width: 58 }}><Input testID={id} aria-label={label} inputMode="numeric" maxLength={2} selectTextOnFocus value={value ? String(value) : ''} placeholder="0" onChange={(v) => set(Math.min(max, +v.replace(/\D/g, '') || 0))} /></View>
        <IconBtn n="add" label={t.more(label)} disabled={value >= max} onPress={() => set(value + 1)} />
      </Row>
    </Row>
  );
}
