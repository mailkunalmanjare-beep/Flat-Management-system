// Ports of ui_kit/lib/src/{card,widgets}.dart and the text and button styles of theme.dart.
import React, { createContext, useContext, useState, type ReactNode } from 'react';
import { ActivityIndicator, Pressable, Text, View, type StyleProp, type TextStyle, type ViewStyle } from 'react-native';
import { initials } from '../core/format';
import { Art, artOf, type ArtName } from './art';
import { Ic, LineIcon } from './icons';
import { act } from './overlay';
import { C, FONT, heroBg, R, shadow, tone, usePhone, type Tone, type Weight } from './theme';

type TProps = { children?: ReactNode; s?: number; w?: Weight; c?: string; max?: number; center?: boolean; right?: boolean; strike?: boolean; lh?: number; ls?: number; sel?: boolean; num?: boolean; style?: StyleProp<TextStyle>; testID?: string; h?: boolean; onPress?: () => void };
const TextCtx = createContext<{ s: number; w: Weight; c: string }>({ s: 14, w: 400, c: C.text });
/** Text style for everything inside (Flutter's DefaultTextStyle). */
export function TextStyle({ s, w, c, children }: { s?: number; w?: Weight; c?: string; children: ReactNode }) {
  const d = useContext(TextCtx);
  return <TextCtx.Provider value={{ s: s ?? d.s, w: w ?? d.w, c: c ?? d.c }}>{children}</TextCtx.Provider>;
}
/** Text. s = size, w = weight, c = colour, max = lines, h = heading for screen readers, sel = can be copied. */
export function T({ children, max, center, right, strike, lh, ls, sel, num, style, h, ...p }: TProps) {
  const d = useContext(TextCtx), s = p.s ?? d.s, w = p.w ?? d.w, c = p.c ?? d.c;
  const plain = typeof children === 'string' || typeof children === 'number';
  return (
    <Text testID={p.testID} onPress={p.onPress} selectable={sel} numberOfLines={max} role={h ? 'heading' : undefined} style={[{ fontFamily: FONT[w], fontSize: s, color: c, lineHeight: Math.round(s * (lh ?? 1.5)), textAlign: center ? 'center' : right ? 'right' : undefined, letterSpacing: ls, textDecorationLine: strike ? 'line-through' : undefined, fontVariant: num ? ['tabular-nums'] : undefined }, style]}>
      {plain ? children : <TextCtx.Provider value={{ s, w, c }}>{children}</TextCtx.Provider>}
    </Text>
  );
}
/** Plain text becomes <T>; anything else stays as it is. */
export const txt = (v: ReactNode, p: TProps = {}) => (typeof v === 'string' || typeof v === 'number' ? <T {...p}>{v}</T> : v);

type Box = { children?: ReactNode; gap?: number; style?: StyleProp<ViewStyle>; wrap?: boolean; between?: boolean; top?: boolean; end?: boolean; flex?: boolean; testID?: string };
export const Row = ({ children, gap = 0, style, wrap, between, top, end, flex, testID }: Box) => <View testID={testID} style={[{ flexDirection: 'row', alignItems: top ? 'flex-start' : 'center', gap, flexWrap: wrap ? 'wrap' : undefined, justifyContent: between ? 'space-between' : end ? 'flex-end' : undefined }, flex && { flex: 1 }, style]}>{children}</View>;
export const Col = ({ children, gap = 0, style, flex, testID }: Box) => <View testID={testID} style={[{ gap }, flex && { flex: 1, minWidth: 0 }, style]}>{children}</View>;
export const Gap = ({ h, w }: { h?: number; w?: number }) => <View style={{ height: h, width: w }} />;
export const Line = ({ v = 0 }: { v?: number }) => <View style={{ height: 1, backgroundColor: C.divider, marginVertical: v }} />;
export const Spinner = ({ pad = 48 }: { pad?: number }) => <View testID="spinner" style={{ padding: pad, alignItems: 'center' }}><ActivityIndicator color={C.primary} size="large" /></View>;

export type BtnProps = { label?: ReactNode; onPress?: () => unknown; kind?: 'filled' | 'outlined' | 'text'; icon?: string; disabled?: boolean; busy?: boolean; danger?: boolean; small?: boolean; style?: StyleProp<ViewStyle>; testID?: string; children?: ReactNode };
/** While what `onPress` returns is still running the button waits; an error it throws is shown as a message. */
export function Btn({ label, onPress, kind = 'filled', icon, disabled, busy: given, danger, small, style, testID, children }: BtnProps) {
  const [own, setOwn] = useState(false);
  const busy = given || own, off = disabled || busy || !onPress;
  const fg = kind === 'filled' ? '#fff' : kind === 'text' ? (danger ? C.danger : C.link) : danger ? C.danger : C.text;
  return (
    <Pressable testID={testID} role="button" aria-disabled={off} aria-busy={busy} disabled={off} onPress={() => void act(onPress!, setOwn)}
      style={({ pressed }) => [{ minHeight: small ? 36 : 46, minWidth: 44, paddingHorizontal: small ? 14 : kind === 'filled' ? 22 : kind === 'text' ? 12 : 20, paddingVertical: small ? 5 : 8, borderRadius: 999, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, opacity: disabled || !onPress ? 0.45 : pressed ? 0.8 : 1 },
        kind === 'filled' && { backgroundColor: danger ? C.danger : C.primary, boxShadow: off || danger ? undefined : shadow.button }, kind === 'outlined' && { backgroundColor: C.surface, borderWidth: 1.5, borderColor: danger ? C.danger : C.text }, style]}>
      {busy ? <ActivityIndicator size="small" color={fg} /> : icon ? <Ic n={icon} size={18} color={fg} /> : null}
      {children ?? (label != null && <T w={500} s={small ? 13 : 14} c={fg} center style={{ flexShrink: 1 }}>{label}</T>)}
    </Pressable>
  );
}
export function IconBtn({ n, d, label, onPress, color = C.text, size = 22, disabled, testID, children }: { n?: string; d?: string; label: string; onPress?: () => unknown; color?: string; size?: number; disabled?: boolean; testID?: string; children?: ReactNode }) {
  const [busy, setBusy] = useState(false), off = disabled || busy || !onPress;
  return (
    <Pressable testID={testID} role="button" aria-label={label} disabled={off} onPress={() => void act(onPress!, setBusy)} hitSlop={4}
      style={({ pressed }) => ({ width: 44, height: 44, borderRadius: 22, alignItems: 'center', justifyContent: 'center', opacity: off && !busy ? 0.4 : pressed ? 0.6 : 1 })}>
      {children ?? (busy ? <ActivityIndicator size="small" color={color} /> : d ? <LineIcon d={d} size={size} color={color} /> : <Ic n={n!} size={size} color={color} />)}
    </Pressable>
  );
}

/** White card with a thin border; dark = navy, hero = blue. With onPress the whole card is a button. */
export function Card({ children, pad, dark, hero, color, style, onPress, testID, gap }: { children?: ReactNode; pad?: number; dark?: boolean; hero?: boolean; color?: string; style?: StyleProp<ViewStyle>; onPress?: () => unknown; testID?: string; gap?: number }) {
  const phone = usePhone();
  const st: StyleProp<ViewStyle> = [{ padding: pad ?? (phone ? 16 : 22), backgroundColor: color ?? (dark ? C.navy : C.surface), borderRadius: R.card, gap }, hero && heroBg, !(dark || hero || color) && { borderWidth: 1, borderColor: C.border }, hero && { boxShadow: shadow.raised }, style];
  const body = dark || hero ? <TextStyle c="#fff">{children}</TextStyle> : children;
  return onPress ? <Pressable testID={testID} role="button" onPress={() => void act(onPress)} style={({ pressed }) => [st, pressed && { opacity: 0.85 }]}>{body}</Pressable> : <View testID={testID} style={st}>{body}</View>;
}
export const H2 = ({ children, c }: { children: ReactNode; c?: string }) => <T s={18} w={600} c={c} h>{children}</T>;
export const CardHeader = ({ title, trailing, color }: { title: string; trailing?: ReactNode; color?: string }) => <Row gap={8}><View style={{ flex: 1 }}><H2 c={color}>{title}</H2></View>{trailing}</Row>;

export function ErrorBanner({ message, traceId, testID }: { message: string; traceId?: string | null; testID?: string }) {
  return <View testID={testID} role="alert" style={{ padding: 12, backgroundColor: C.dangerSoft, borderRadius: R.sm }}><T c={C.danger} w={500}>{message}</T>{!!traceId && <T s={12} c={C.textMuted} sel>{`# ${traceId}`}</T>}</View>;
}
/** Soft coloured note box with an icon. */
export const Note = ({ children, t = 'primary', icon, action }: { children: ReactNode; t?: Tone; icon?: string; action?: ReactNode }) => (
  <Row gap={10} style={{ backgroundColor: tone[t][1], borderRadius: R.sm, padding: 12 }}>{icon && <Ic n={icon} color={tone[t][0]} />}<View style={{ flex: 1 }}>{txt(children, { c: tone[t][0], s: 13 })}</View>{action}</Row>
);

export function Chip({ label, t }: { label: string; t: Tone }) {
  const [fg, bg] = tone[t];
  return <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, alignSelf: 'flex-start', maxWidth: '100%', paddingHorizontal: 10, paddingVertical: 3, borderRadius: 999, backgroundColor: bg }}><View style={{ width: 6, height: 6, borderRadius: 3, backgroundColor: fg }} /><T s={11} w={500} c={fg} style={{ flexShrink: 1 }}>{label}</T></View>;
}
/** Grey choice pill (Flutter ChoiceChip / FilterChip). */
export const ChoiceChip = ({ label, on, onPress, icon, testID }: { label: string; on?: boolean; onPress?: () => void; icon?: string; testID?: string }) => (
  <Pressable testID={testID} role="button" aria-selected={on} onPress={onPress} style={({ pressed }) => ({ flexDirection: 'row', gap: 6, alignItems: 'center', minHeight: 38, paddingHorizontal: 14, paddingVertical: 7, borderRadius: 999, backgroundColor: on ? C.primarySoft : C.chip, opacity: pressed ? 0.7 : 1 })}>
    {on ? <Ic n="check" size={16} color={C.primaryDark} /> : icon ? <Ic n={icon} size={16} color={C.text} /> : null}<T s={13} w={on ? 500 : 400} c={on ? C.primaryDark : C.text}>{label}</T>
  </Pressable>
);
export function IconTile({ n, d, size = 40, t, selected }: { n?: string; d?: string; size?: number; t?: Tone; selected?: boolean }) {
  const [fg, bg] = t ? tone[t] : [C.link, C.primarySoft], c = selected ? '#fff' : fg;
  return <View style={{ width: size, height: size, alignItems: 'center', justifyContent: 'center', backgroundColor: selected ? 'rgba(255,255,255,0.18)' : bg, borderRadius: size >= 44 ? R.md : size <= 32 ? 10 : R.sm }}>{d ? <LineIcon d={d} size={size * 0.5} color={c} /> : <Ic n={n!} size={size * 0.5} color={c} />}</View>;
}
export const Initials = ({ name, size = 36, t = 'primary' }: { name: string; size?: number; t?: Tone }) => (
  <View aria-hidden style={{ width: size, height: size, borderRadius: size / 2, alignItems: 'center', justifyContent: 'center', backgroundColor: tone[t][1] }}><T s={size >= 40 ? 13 : 12} w={600} c={tone[t][0]}>{initials(name)}</T></View>
);
/** P1-UX-03: up to four large round buttons under the main card of a home page; the first one stands out in gold. */
export const RoundButtons = ({ items }: { items: { icon: string; label: string; onPress: () => unknown }[] }) => (
  <Row gap={8} style={{ alignItems: 'flex-start' }}>{items.map((x, i) => (
    <Pressable key={x.label} testID={'quick-' + i} role="button" aria-label={x.label} onPress={() => void act(x.onPress)} style={({ pressed }) => ({ flex: 1, minWidth: 0, alignItems: 'center', gap: 6, opacity: pressed ? 0.7 : 1 })}>
      <View style={{ width: 58, height: 58, borderRadius: 20, alignItems: 'center', justifyContent: 'center', borderWidth: i ? 1 : 0, borderColor: C.border, backgroundColor: i ? C.surface : C.gold }}><Ic n={x.icon} size={26} color={i ? C.primary : C.navy} /></View>
      <T s={13} w={500} lh={1.25} center max={2}>{x.label}</T>
    </Pressable>
  ))}</Row>
);
/** `art`: another picture than the icon's own; null = only the icon. */
export function EmptyState({ icon, message, action, onAction, art = artOf[icon] }: { icon: string; message: string; action?: string; onAction?: () => unknown; art?: ArtName | null }) {
  return <View style={{ paddingVertical: art ? 28 : 48, paddingHorizontal: 24, alignItems: 'center', gap: 16 }}>{art ? <Art pic={art} size={160} /> : <IconTile n={icon} />}<T center>{message}</T>{action && <Btn label={action} onPress={onAction} />}</View>;
}
/** Label and value side by side; on phones the label is above the value. */
export function Detail({ k, v, kw = 150, ks, gap = 4 }: { k: string; v: ReactNode; kw?: number; ks?: number; gap?: number }) {
  const phone = usePhone(), label = <T c={C.textMuted} s={phone ? 13 : ks}>{k}</T>;
  return phone ? <View style={{ paddingVertical: gap }}>{label}{txt(v, { sel: true })}</View> : <Row top style={{ paddingVertical: gap }}><View style={{ width: kw, paddingRight: 8 }}>{label}</View><View style={{ flex: 1 }}>{txt(v, { sel: true })}</View></Row>;
}
/** Flutter's ListTile: leading, title, subtitle, trailing. */
export function Tile({ lead, icon, title, sub, trail, onPress, pad = 0, testID, dense }: { lead?: ReactNode; icon?: string; title: ReactNode; sub?: ReactNode; trail?: ReactNode; onPress?: () => unknown; pad?: number; testID?: string; dense?: boolean }) {
  const body = <>{lead ?? (icon && <Ic n={icon} color={C.textSecondary} size={22} />)}<View style={{ flex: 1, minWidth: 0 }}>{txt(title, { w: 500 })}{txt(sub, { s: 13, c: C.textMuted })}</View>{trail}</>;
  const st: ViewStyle = { flexDirection: 'row', alignItems: 'center', gap: 14, minHeight: dense ? 44 : 56, paddingVertical: dense ? 4 : 8, paddingHorizontal: pad };
  return onPress ? <Pressable testID={testID} role="button" onPress={() => void act(onPress)} style={({ pressed }) => [st, { borderRadius: 12 }, pressed && { backgroundColor: C.primarySoft }]}>{body}</Pressable> : <View testID={testID} style={st}>{body}</View>;
}
export const SectionTitle = ({ children, action }: { children: string; action?: ReactNode }) => <Row gap={8} style={{ paddingTop: 20, paddingBottom: 8, paddingHorizontal: 4 }}><View style={{ flex: 1 }}><H2>{children}</H2></View>{action}</Row>;
