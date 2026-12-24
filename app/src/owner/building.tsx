// Port of admin_web/lib/screens/building_view.dart (P1-PROP-06): a block drawn like the real building, top floor first.
import React, { useState } from 'react';
import { Pressable, useWindowDimensions, View } from 'react-native';
import { inr } from '../core/format';
import { Card, Chip, Line, Row, T } from '../ui/base';
import { Ic } from '../ui/icons';
import { Menu, MoreMenu } from '../ui/overlay';
import { C, R, usePhone } from '../ui/theme';
import { flatTone, t } from './ui';

/** A flat as the pages use it: `due`/`overdue` from v_flat_balance, the tenant's name, and whether that tenant has no lease yet. */
export type Flat = { id: string; block_id: string | null; number: string; floor: number | null; type: string; area_sqft: number | null; status: string; due: number; overdue: number; occupant: string | null; leaseMissing: boolean };
export const floorLabel = (f: number | null) => (f == null ? t.otherFloor : f === 0 ? t.groundFloor : f < 0 ? t.basementN(-f) : t.floorN(f));
export const typeLabel = (type: string) => (type === 'ROOM' ? t.singleRoom : type === 'SHOP' ? t.shop : type === 'OFFICE' ? t.office : type);
export const flatStatusLabel = (s: string) => (s === 'OCCUPIED' ? t.statusOccupied : s === 'MAINTENANCE' ? t.statusMaintenance : t.statusVacant);
/** "Lease missing": a tenant lives there without one (the stored status stays Vacant, P1-PROP-05). */
export const FlatChip = ({ status, leaseMissing }: { status: string; leaseMissing?: boolean }) => (leaseMissing ? <Chip label={t.leaseMissing} t="warning" /> : <Chip label={flatStatusLabel(status)} t={flatTone(status)} />);
/** 2 before 10, 99 before 101. */
export const byNumber = (a: Flat, b: Flat) => a.number.length - b.number.length || (a.number < b.number ? -1 : 1);

type On = (f: Flat) => unknown;
type Props = { title: string; flats: Flat[]; matches: (f: Flat) => boolean; onOpen: On; onRenameBlock?: () => unknown; onDeleteBlock?: () => unknown; onDeleteAll?: () => unknown; onEditFlat?: On; onDeleteFlat?: On; onAddFloor?: () => unknown; onAddFlat?: (floor: number) => unknown; onDeleteFloor?: (floor: number) => unknown };
/** Flats that fail `matches` fade, so the building keeps its shape. */
export function BuildingView({ title, flats, matches, onOpen, onRenameBlock, onDeleteBlock, onDeleteAll, onEditFlat, onDeleteFlat, onAddFloor, onAddFlat, onDeleteFloor }: Props) {
  const phone = usePhone(), narrow = useWindowDimensions().width < 600, [w, setW] = useState(300), n = Math.min(6, Math.max(2, Math.floor(w / 140))), count = (s: string) => flats.filter((f) => f.status === s).length;
  const floors = [...new Set(flats.map((f) => f.floor))].sort((a, b) => (a == null ? 1 : b == null ? -1 : b - a));
  const highest = floors[0], dropTop = onDeleteFloor && floors.length > 1 && highest != null ? () => onDeleteFloor(highest) : undefined, width = phone ? (w - 8 * (n - 1)) / n : 118;
  // no menu on phones (too small to tap): the flat's page has Edit and Archive
  const tiles = (floor: number | null) => <Row wrap top gap={8}>{flats.filter((f) => f.floor === floor).sort(byNumber).map((f) => <Tile key={f.id} f={f} faded={!matches(f)} onOpen={onOpen} width={width} onEdit={phone ? undefined : onEditFlat} onDelete={phone ? undefined : onDeleteFlat} />)}</Row>;
  const plus = (floor: number | null) => onAddFlat && floor != null && <Add label={t.addFlatOn(floorLabel(floor))} width={44} height={phone ? 36 : 76} onPress={() => onAddFlat(floor)} />;
  return (
    <Card pad={narrow ? 14 : 22} gap={8}>
      <Row>
        <Row wrap between flex style={{ columnGap: 12 }}><T s={16} w={600} h>{title}</T><T s={13} c={C.textMuted}>{t.blockSummary(flats.length, count('OCCUPIED'), count('VACANT'))}</T></Row>
        {(onRenameBlock || onDeleteBlock || onDeleteAll || dropTop) && <MoreMenu label={t.blockOptions} items={[onRenameBlock && { icon: 'edit_outlined', label: t.renameBlock, onPress: onRenameBlock }, dropTop && { icon: 'delete_outline', label: t.deleteFloor(floorLabel(highest)), onPress: dropTop, danger: true }, onDeleteBlock && { icon: 'delete_outline', label: t.deleteBlock, onPress: onDeleteBlock, danger: true }, onDeleteAll && { icon: 'delete_outline', label: t.deleteAllFlats, onPress: onDeleteAll, danger: true }]} />}
      </Row>
      {onAddFloor && <Add testID="addFloor" label={t.addFloor} text height={44} onPress={onAddFloor} />}
      <View onLayout={(e) => setW(e.nativeEvent.layout.width)}>
        {floors.map((floor) => {
          const name = <T s={13} w={500} c={C.textSecondary}>{floorLabel(floor)}</T>;
          return <View key={String(floor)}><Line />{phone ? <View style={{ paddingVertical: 10, gap: 6 }}><Row between>{name}{plus(floor)}</Row>{tiles(floor)}</View> : <Row top gap={8} style={{ paddingVertical: 10 }}><View style={{ width: narrow ? 62 : 92, paddingTop: 12 }}>{name}</View><View style={{ flex: 1 }}>{tiles(floor)}</View>{plus(floor)}</Row>}</View>;
        })}
      </View>
    </Card>
  );
}
/** A dashed place where something new can go. */
function Add({ label, text, width, height, onPress, testID }: { label: string; text?: boolean; width?: number; height: number; onPress: () => unknown; testID?: string }) {
  return (
    <Pressable testID={testID} role="button" aria-label={label} onPress={() => void onPress()} style={({ pressed }) => ({ width, minHeight: height, flexDirection: 'row', gap: 6, alignItems: 'center', justifyContent: 'center', borderRadius: R.sm, borderWidth: 1, borderStyle: 'dashed', borderColor: C.primary, opacity: pressed ? 0.6 : 1 })}>
      <Ic n="add" size={20} color={C.primary} />{text && <T w={500} c={C.primary}>{label}</T>}
    </Pressable>
  );
}
/** Colour never alone: the last line always says it. */
function look(f: Flat): [bg: string, fg: string, state: string] {
  if (f.leaseMissing) return [C.warningSoft, C.warning, t.leaseMissing];
  if (f.status === 'VACANT') return [C.neutralSoft, C.neutral, t.statusVacant];
  if (f.status === 'MAINTENANCE') return [C.surface, C.warning, t.statusMaintenance];
  if (f.overdue > 0) return [C.dangerSoft, C.danger, t.overdueAmount(inr(f.due))];
  if (f.due > 0) return [C.warningSoft, C.warning, t.dueAmount(inr(f.due))];
  return [C.successSoft, C.success, t.duePaid];
}
function Tile({ f, faded, width, onOpen, onEdit, onDelete }: { f: Flat; faded: boolean; width: number; onOpen: On; onEdit?: On; onDelete?: On }) {
  const [bg, fg, state] = look(f), menu = !!(onEdit || onDelete), occupied = f.status === 'OCCUPIED';
  return (
    <View style={{ width, opacity: faded ? 0.25 : 1 }}>
      <Pressable role="button" onPress={() => void onOpen(f)} style={({ pressed }) => ({ minHeight: 76, paddingHorizontal: 12, paddingVertical: 8, borderRadius: R.sm, borderWidth: 1, borderColor: f.status === 'MAINTENANCE' ? C.warning : 'transparent', backgroundColor: bg, opacity: pressed ? 0.7 : 1 })}>
        <Row gap={4} style={{ paddingRight: menu ? 18 : 0 }}><View style={{ flex: 1 }}><T s={15} w={600} max={1}>{f.number}</T></View><T s={11} c={C.textSecondary}>{typeLabel(f.type)}</T></Row>
        {f.occupant && (occupied || f.leaseMissing) && <T s={12} lh={1.3} max={1}>{f.occupant}</T>}
        <T s={12} lh={1.3} w={500} c={fg} max={1}>{state}</T>
      </Pressable>
      {menu && (
        <Menu testID={'flatMenu' + f.id} label={t.flatOptions} style={{ position: 'absolute', right: 2, top: 4, width: 28, height: 28, alignItems: 'center', justifyContent: 'center' }}
          items={[onEdit && { icon: 'edit_outlined', label: t.edit, onPress: () => onEdit(f) }, onDelete && { icon: 'delete_outline', label: occupied ? t.endLeaseFirst : t.delete, danger: true, off: occupied, onPress: () => onDelete(f) }]}><Ic n="more_vert" size={18} color={C.textSecondary} /></Menu>
      )}
    </View>
  );
}
