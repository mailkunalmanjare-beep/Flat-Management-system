// Ports of ui_kit/lib/src/{kpi,money_tracker}.dart: KPI tiles, month bars, table, pill tabs, month tracker.
import React, { Children, isValidElement, useState, type ReactElement, type ReactNode } from 'react';
import { Pressable, ScrollView, useWindowDimensions, View, type LayoutChangeEvent } from 'react-native';
import { fmtDate, fmtPeriod, inr } from '../core/format';
import type { MonthRow, MonthState, Rec } from '../core/money';
import { Art, type ArtName } from './art';
import { Chip, Col, Row, T, TextStyle, txt } from './base';
import { Ic } from './icons';
import { act } from './overlay';
import { C, isWeb, R, shadow, tone, usePhone, type Tone } from './theme';

export function GoButton({ onPress, light, label }: { onPress: () => unknown; light?: boolean; label: string }) {
  return <Pressable role="button" aria-label={label} hitSlop={8} onPress={() => void act(onPress)} style={{ width: 30, height: 30, borderRadius: 15, alignItems: 'center', justifyContent: 'center', backgroundColor: C.surface, borderWidth: light ? 0 : 1, borderColor: C.hatch }}><Ic n="north_east" size={14} color={light ? C.primary : C.text} /></Pressable>;
}
export type KpiProps = { label: string; value: string; caption?: string | null; tag?: string | null; tagTone?: Tone; suffix?: string; hero?: boolean; danger?: boolean; positive?: boolean; large?: boolean; onPress?: () => unknown; testID?: string; /** A picture at the right edge, when the tile is wide enough for it and the amount. */ art?: ArtName };
/** About how wide a text is, in font sizes: an amount shrinks to stay on one line. */
const textEms = (x: string) => Math.max(1, [...x].reduce((n, c) => n + (/[,. ]/.test(c) ? 0.32 : 0.68), 0));
/** KPI tile; large = dashboard style; hero = the one blue tile in a row. */
export function Kpi({ label, value, caption, tag, tagTone = 'primary', suffix, hero, danger, positive, large, onPress, testID, art }: KpiProps) {
  const phone = usePhone(), [w, setW] = useState(0), base = large ? 36 : 28, fg = hero ? '#fff' : C.text, vc = hero ? '#fff' : danger ? C.danger : positive ? C.success : C.text, [tf, tb] = hero ? ['#fff', 'rgba(255,255,255,0.18)'] : tone[tagTone], r = large ? R.card : R.lg;
  const pic = art && w >= 270 ? 80 : 0, room = w - pic; // the amount and the caption stay beside the picture
  const body = (
    <>
      {pic > 0 && <Art pic={art!} size={pic} style={{ position: 'absolute', right: 14, bottom: 8 }} />}
      <Row gap={6}><View style={{ flex: 1 }}><T s={large ? 15 : 13} w={large ? 500 : 400} c={fg} style={{ opacity: large ? 1 : 0.85 }}>{label}</T></View>{large && onPress && <GoButton onPress={onPress} light={hero} label={label} />}</Row>
      <T s={large ? 36 : 28} w={600} c={vc} lh={1.2} ls={large ? -0.8 : 0} num max={1} style={{ marginTop: large ? 10 : 6, fontSize: w ? Math.max(16, Math.min(base, Math.floor(room / textEms(value + (suffix ?? ''))))) : base }}>{value}{suffix && <T s={large ? 20 : 16} w={500} c={hero ? 'rgba(255,255,255,0.7)' : C.textMuted}>{` ${suffix}`}</T>}</T>
      {(caption || tag) && <Row wrap gap={6} style={{ marginTop: large ? 10 : 2, paddingRight: pic }}>{tag && <View style={{ paddingHorizontal: 7, paddingVertical: 2, borderRadius: 6, backgroundColor: tb }}><T s={12} c={tf}>{tag}</T></View>}{caption && <T s={12} c={hero ? C.primaryTint : C.textMuted}>{caption}</T>}</Row>}
    </>
  );
  const pad = phone ? 14 : large ? 21 : 19, onLayout = (e: LayoutChangeEvent) => setW(e.nativeEvent.layout.width - 2 * pad - 2);
  const st = { flex: 1, padding: pad, borderRadius: r, borderWidth: 1, borderColor: hero ? C.primary : C.border, backgroundColor: hero ? C.primary : C.surface, boxShadow: hero ? shadow.raised : undefined };
  return onPress ? <Pressable testID={testID} role="button" onLayout={onLayout} onPress={() => void act(onPress)} style={({ pressed }) => [st, pressed && { opacity: 0.85 }]}>{body}</Pressable> : <View testID={testID} onLayout={onLayout} style={st}>{body}</View>;
}
/** KPI tiles in equal columns: ≥ 1400 → 4, ≥ 1024 → 3, else 2; on narrow phones the blue tile and a left-over one take the full width. */
export const kpiColumns = (w: number) => (w >= 1400 ? 4 : w >= 1024 ? 3 : 2);
export function KpiGrid({ children, gap = 16 }: { children: ReactNode; gap?: number }) {
  const { width } = useWindowDimensions(), all = Children.toArray(children) as ReactElement<KpiProps>[], rows: ReactNode[][] = [];
  const n = kpiColumns(width), narrow = width < 600, g = narrow ? 12 : gap;
  let i = 0;
  if (narrow && isValidElement(all[0]) && all[0].props.hero) rows.push([all[i++]]);
  for (; i < all.length; i += n) { const r: ReactNode[] = all.slice(i, i + n); while (!narrow && r.length < n) r.push(null); rows.push(r); }
  return <Col gap={g}>{rows.map((r, k) => <View key={k} style={{ flexDirection: 'row', gap: g, alignItems: 'stretch' }}>{r.map((c, j) => <View key={j} style={{ flex: 1, minWidth: 0 }}>{c}</View>)}</View>)}</Col>;
}
/** Month bars: the current one blue with its value in a navy bubble. */
export function MonthBars({ labels, values, format, height = 200, bubble }: { labels: string[]; values: number[]; format: (v: number) => string; height?: number; bubble?: (v: number) => string }) {
  const max = Math.max(0, ...values), last = values.length - 1, phone = usePhone(), room = 78 * Math.min(2, useWindowDimensions().fontScale || 1);
  return (
    <View role="img" aria-label={values.map((v, i) => `${labels[i]} ${format(v)}`).join(', ')} style={{ height, flexDirection: 'row', alignItems: 'flex-end' }}>
      {values.map((v, i) => (
        <View key={i} {...({ title: `${labels[i]}: ${format(v)}` } as any)} style={{ flex: 1, paddingHorizontal: phone ? 2 : 5, alignItems: 'center' }}>
          {i === last && <View style={{ marginBottom: 8, paddingHorizontal: phone ? 5 : 8, paddingVertical: 3, borderRadius: 8, backgroundColor: C.navy }}><T s={11} w={600} c="#fff" max={1}>{(bubble ?? format)(v)}</T></View>}
          <View style={{ width: '100%', maxWidth: 54, height: max ? 8 + ((height - room) * v) / max : 8, borderRadius: 99, backgroundColor: i === last ? C.primary : i === last - 1 ? C.primaryMid : C.primaryMuted }} />
          <T s={12} c={i === last ? C.text : C.textMuted} w={i === last ? 600 : 400} max={1} style={{ marginTop: 8 }}>{labels[i]}</T>
        </View>
      ))}
    </View>
  );
}

type Cell = ReactNode;
export type TableProps = { columns: string[]; rows: Cell[][]; numeric?: number[]; onRow?: (i: number) => unknown; flex?: number[]; minWidth?: number; dimmed?: (i: number) => boolean; phoneTitle?: number; phoneTrailing?: number };
/** Rows and columns; below 700 px each row is a card: title, status beside it, the other columns as label and value, buttons at the bottom. */
export function Table({ columns, rows, numeric = [], onRow, flex, minWidth = 720, dimmed, phoneTitle = 0, phoneTrailing }: TableProps) {
  const { width, fontScale } = useWindowDimensions(), [w, setW] = React.useState(0);
  const wrap = (r: number, st: any, body: ReactNode) => (onRow ? <Pressable key={r} role={isWeb ? undefined : 'button'} onPress={() => void act(() => onRow(r))} style={({ pressed, hovered }: any) => [st, (pressed || hovered) && { backgroundColor: C.primarySoft }]}>{body}</Pressable> : <View key={r} style={st}>{body}</View>);
  if (width < 700) {
    const facts = columns.map((_, i) => i).filter((i) => i !== phoneTitle && i !== phoneTrailing && columns[i]), pair = (width - 72) / 2 >= 110 * (fontScale || 1), step = pair ? 2 : 1;
    const fact = (row: Cell[], i: number) => <View style={{ flex: 1, minWidth: 0 }}><T s={12} c={C.textMuted}>{columns[i]}</T>{txt(row[i])}</View>;
    return (
      <Col gap={10}>
        {rows.map((row, r) => wrap(r, { padding: 14, gap: 10, borderRadius: R.lg, borderWidth: 1, borderColor: C.border, backgroundColor: C.surface, opacity: dimmed?.(r) ? 0.6 : 1 }, (
          <>
            <View style={{ flexDirection: pair ? 'row' : 'column', gap: 8, alignItems: pair ? 'center' : 'flex-start' }}><View style={{ flex: pair ? 1 : undefined }}><TextStyle s={16} w={600}>{txt(row[phoneTitle])}</TextStyle></View>{phoneTrailing != null && <View style={{ maxWidth: pair ? 170 : undefined }}>{txt(row[phoneTrailing])}</View>}</View>
            {facts.filter((_, k) => k % step === 0).map((i, k) => <View key={i} style={{ flexDirection: 'row', gap: 12 }}>{fact(row, i)}{pair && (facts[k * 2 + 1] != null ? fact(row, facts[k * 2 + 1]) : null)}</View>)}
            {columns.map((c, i) => (!c && i !== phoneTitle && i !== phoneTrailing && row[i] ? <View key={'b' + i}>{row[i]}</View> : null))}
          </>
        )))}
      </Col>
    );
  }
  const cells = (row: Cell[], head?: boolean) => row.map((c, i) => <View key={i} style={{ flex: flex?.[i] ?? 1, minWidth: 0, paddingHorizontal: 14, alignItems: numeric.includes(i) ? 'flex-end' : 'flex-start' }}>{txt(c, head ? { max: 1 } : { right: numeric.includes(i) })}</View>);
  const table = (
    <View style={{ width: w && w < minWidth ? minWidth : '100%' }}>
      <View style={{ flexDirection: 'row', paddingVertical: 12, backgroundColor: C.surfaceAlt, borderRadius: R.sm }}><TextStyle s={12} w={500} c={C.textSecondary}>{cells(columns, true)}</TextStyle></View>
      <TextStyle s={13}>{rows.map((row, r) => wrap(r, { flexDirection: 'row', alignItems: 'center', minHeight: 56, paddingVertical: 10, borderBottomWidth: 1, borderColor: C.divider, opacity: dimmed?.(r) ? 0.6 : 1 }, cells(row)))}</TextStyle>
    </View>
  );
  return <View onLayout={(e) => setW(e.nativeEvent.layout.width)}>{w && w < minWidth ? <ScrollView horizontal>{table}</ScrollView> : table}</View>;
}

export function PillTabs({ labels, selected, onSelect, counts }: { labels: string[]; selected: number; onSelect: (i: number) => void; counts?: (number | string | null | undefined)[] }) {
  const phone = usePhone();
  return (
    <View role="tablist" style={{ flexDirection: 'row', flexWrap: 'wrap', alignSelf: 'flex-start', padding: 4, columnGap: phone ? 0 : 6, rowGap: 4, borderRadius: 24, backgroundColor: C.surfaceAlt }}>
      {labels.map((l, i) => { const on = i === selected; return (
        <Pressable key={i} role="tab" aria-selected={on} onPress={() => onSelect(i)} style={{ paddingHorizontal: 14, paddingVertical: phone ? 12 : 7, minHeight: phone ? 48 : 34, minWidth: 44, alignItems: 'center', justifyContent: 'center', borderRadius: 99, backgroundColor: on ? C.surface : undefined, boxShadow: on ? '0 2px 6px rgba(0,0,0,0.06)' : undefined }}>
          <T s={13} w={on ? 500 : 400} c={on ? C.text : C.textSecondary}>{l}{counts?.[i] != null && <T c={C.textMuted} w={400}>{` ${counts[i]}`}</T>}</T>
        </Pressable>
      ); })}
    </View>
  );
}

export const monthTone = (s: MonthState): Tone => ({ paid: 'success', partPaid: 'warning', overdue: 'danger', notPaid: 'warning', upcoming: 'primary', noBill: 'neutral' } as const)[s];
export type TrackerLabels = { month: string; billed: string; paid: string; balance: string; dueDate: string; paidOn: string; status: string; receipt: string; late: string; state: (s: MonthState) => string };
/** Month · Billed · Paid · Balance · Due date · Paid on · Status · Receipt. */
export function MonthTracker({ rows: all, labels: l, onReceipt }: { rows: MonthRow[]; labels: TrackerLabels; onReceipt?: (p: Rec) => unknown }) {
  const phone = usePhone(), rows = phone ? all.filter((r) => r.billed > 0) : all; // twelve cards would be a long page
  if (!rows.length) return <T c={C.textMuted}>{l.state('noBill')}</T>;
  const money = (r: MonthRow, v: number) => (r.billed > 0 ? inr(v, true) : '—');
  return (
    <Table phoneTrailing={6} minWidth={860} numeric={[1, 2, 3]} flex={[2, 2, 2, 2, 2, 2, 3, 2]} columns={[l.month, l.billed, l.paid, l.balance, l.dueDate, l.paidOn, l.status, l.receipt]} dimmed={(r) => rows[r].state === 'noBill'}
      rows={rows.map((r) => [fmtPeriod(r.month), money(r, r.billed), money(r, r.paid), <T c={r.state === 'overdue' ? C.danger : undefined} w={r.balance > 0 ? 600 : undefined}>{money(r, r.balance)}</T>, fmtDate(r.due), fmtDate(r.paidOn),
        <Row wrap gap={4}><Chip label={l.state(r.state)} t={monthTone(r.state)} />{r.late && <Chip label={l.late} t="warning" />}</Row>,
        r.receipt && onReceipt ? <T c={C.link} w={500} onPress={() => void act(() => onReceipt(r.receipt!))}>{r.receipt.receipt_no}</T> : '—'])} />
  );
}
