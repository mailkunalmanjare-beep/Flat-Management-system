// Dialogs, menus, questions and short messages, opened from anywhere (Flutter's showDialog, SnackBar, PopupMenuButton).
import React, { useEffect, useRef, useState, type ReactNode } from 'react';
import { KeyboardAvoidingView, Modal, Platform, Pressable, ScrollView, StyleSheet, useWindowDimensions, View, type StyleProp, type ViewStyle } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { uiWords } from '../core/lang';
import { errorText } from '../core/errors';
import { Store, use } from '../core/store';
import { Btn, IconBtn, Row, T, txt, type BtnProps } from './base';
import { Ic } from './icons';
import { Scroller } from './scroller';
import { C, R, shadow, usePhone } from './theme';

type Close<V> = (value?: V) => void;
type Item = { id: number; render: () => ReactNode; cancel: () => void };
class Layers extends Store { items: Item[] = []; message: { text: string; id: number } | null = null; }
const layers = new Layers();
let next = 0;

/** Resolves with what the dialog closed with; undefined when it was dismissed. */
export function openLayer<V>(render: (close: Close<V>) => ReactNode): Promise<V | undefined> {
  return new Promise((done) => {
    const id = ++next;
    const close: Close<V> = (v) => { if (!layers.items.some((i) => i.id === id)) return; layers.items = layers.items.filter((i) => i.id !== id); layers.changed(); done(v); };
    layers.items = [...layers.items, { id, render: () => render(close), cancel: () => close() }];
    layers.changed();
  });
}
export const openDialog = openLayer;
export function closeAllLayers() { for (const i of [...layers.items]) i.cancel(); }

export function toast(text: string) {
  const id = ++next;
  layers.message = { text, id }; layers.changed();
  setTimeout(() => { if (layers.message?.id === id) { layers.message = null; layers.changed(); } }, Math.max(4000, text.length * 70));
}
/** Runs a handler: `busy` while it works, its error as a message. True when it succeeded. */
export async function act(f: () => unknown, busy?: (b: boolean) => void): Promise<boolean> {
  try {
    const r = f();
    if (r instanceof Promise) { busy?.(true); await r; }
    return true;
  } catch (e) { toast(errorText(e)); return false; } finally { busy?.(false); }
}

function Toast() {
  const l = use(layers), b = useSafeAreaInsets().bottom;
  if (!l.message) return null;
  return <View pointerEvents="none" style={{ position: 'absolute', left: 16, right: 16, bottom: b + 24, alignItems: 'center' }}><View role="status" style={{ backgroundColor: C.navy, borderRadius: R.md, paddingHorizontal: 18, paddingVertical: 12, maxWidth: 560 }}><T c="#fff">{l.message.text}</T></View></View>;
}
export function OverlayHost() {
  const l = use(layers);
  return <>{l.items.map((i, k) => <Modal key={i.id} transparent statusBarTranslucent navigationBarTranslucent animationType="fade" onRequestClose={i.cancel}>{i.render()}{k === l.items.length - 1 && <Toast />}</Modal>)}{!l.items.length && <Toast />}</>;
}

/** A form or details: a window on large screens, a full page on phones with the buttons always visible. `small` = a short question. */
export function Dialog({ title, icon, children, actions = [], width = 420, close, small }: { title: string; icon?: ReactNode; children?: ReactNode; actions?: BtnProps[]; width?: number; close: () => void; small?: boolean }) {
  const phone = usePhone(), i = useSafeAreaInsets(), { height } = useWindowDimensions();
  const body = typeof children === 'string' ? <T c={small ? C.textSecondary : undefined}>{children}</T> : children;
  if (phone && !small)
    return (
      <KeyboardAvoidingView behavior="padding" style={{ flex: 1, backgroundColor: C.surface, paddingTop: i.top, paddingBottom: i.bottom }}>
        <Row style={{ minHeight: 60, borderBottomWidth: 1, borderColor: C.divider, paddingRight: 12 }}><IconBtn n="close" label={uiWords.close} onPress={close} /><View style={{ flex: 1 }}><T s={19} w={600} lh={1.15} max={2} h>{title}</T></View></Row>
        <Scroller style={{ flex: 1 }} contentContainerStyle={{ padding: 16, paddingTop: 20 }}>{icon && <View style={{ alignItems: 'center', marginBottom: 16 }}>{icon}</View>}{body}</Scroller>
        {actions.length > 0 && <View style={{ flexDirection: actions.length > 2 ? 'column-reverse' : 'row', gap: actions.length > 2 ? 8 : 10, paddingHorizontal: 16, paddingTop: 12, paddingBottom: 12, borderTopWidth: 1, borderColor: C.divider }}>{actions.map((a, k) => <Btn key={k} {...a} style={actions.length > 2 ? undefined : { minHeight: 52, flex: (a.kind ?? 'filled') === 'filled' ? 5 : 3 }} />)}</View>}
      </KeyboardAvoidingView>
    );
  return (
    <KeyboardAvoidingView behavior="padding" enabled={Platform.OS !== 'web'} style={{ flex: 1, alignItems: 'center', justifyContent: 'center', padding: 20 }}>
      <Pressable aria-hidden tabIndex={-1} onPress={close} style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(20,24,33,0.45)' }]} />
      <View role="dialog" aria-label={title} style={{ width: width + 48, maxWidth: '100%', maxHeight: height - 48, backgroundColor: C.surface, borderRadius: R.panel, paddingVertical: 22 }}>
        {icon && <View style={{ alignItems: 'center', marginBottom: 12 }}>{icon}</View>}
        <View style={{ paddingHorizontal: 24, paddingBottom: 14 }}><T s={20} w={600} lh={1.3} h>{title}</T></View>
        {body != null && <Scroller style={{ flexGrow: 0, flexShrink: 1 }} contentContainerStyle={{ paddingHorizontal: 24, paddingVertical: 6 }}>{body}</Scroller>}
        {actions.length > 0 && <Row gap={8} wrap end style={{ paddingHorizontal: 24, paddingTop: 16 }}>{actions.map((a, k) => <Btn key={k} {...a} />)}</Row>}
      </View>
    </KeyboardAvoidingView>
  );
}
/** "Are you sure?"; true when confirmed. */
export const confirm = (o: { title: string; body?: ReactNode; ok: string; cancel: string; danger?: boolean }) =>
  openLayer<boolean>((close) => <Dialog small title={o.title} close={() => close(false)} actions={[{ label: o.cancel, kind: 'text', onPress: () => close(false) }, { label: o.ok, danger: o.danger, onPress: () => close(true), testID: 'confirm' }]}>{o.body}</Dialog>).then((v) => v === true);

export type MenuItem = { label: string; onPress: () => unknown; icon?: string; danger?: boolean; on?: boolean; off?: boolean } | false | null | undefined;
type Rect = { x: number; y: number; w: number; h: number };
function MenuCard({ at, items, close, match }: { at: Rect; items: Exclude<MenuItem, false | null | undefined>[]; close: () => void; match?: boolean }) {
  const win = useWindowDimensions(), [size, setSize] = useState<{ w: number; h: number }>();
  const below = win.height - at.y - at.h - 12, max = Math.max(below, at.y - 12, 160), up = !!size && size.h > below && at.y > below;
  const place: ViewStyle = { left: Math.max(8, Math.min(at.x, win.width - (size?.w ?? 0) - 8)), top: up ? Math.max(8, at.y - size!.h - 6) : Math.min(at.y + at.h + 6, win.height - (size?.h ?? 0) - 8) };
  return (
    <View style={{ flex: 1 }}>
      <Pressable aria-hidden tabIndex={-1} onPress={close} style={StyleSheet.absoluteFill} />
      <View role="menu" onLayout={(e) => setSize({ w: e.nativeEvent.layout.width, h: e.nativeEvent.layout.height })} style={[{ position: 'absolute', backgroundColor: C.surface, borderRadius: R.md, boxShadow: shadow.menu, minWidth: match ? at.w : 180, maxWidth: match ? at.w : 340, maxHeight: Math.min(max, 400), opacity: size ? 1 : 0 }, place]}>
        <ScrollView contentContainerStyle={{ paddingVertical: 6 }} keyboardShouldPersistTaps="handled">
          {items.map((i, k) => (
            <Pressable key={k} role="menuitem" aria-selected={i.on} disabled={i.off} aria-disabled={i.off} onPress={() => { close(); act(i.onPress); }} style={({ pressed }) => [{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 46, paddingHorizontal: 16, paddingVertical: 8 }, (pressed || i.on) && { backgroundColor: C.primarySoft }]}>
              {i.icon && <Ic n={i.icon} size={18} color={i.off ? C.textMuted : i.danger ? C.danger : C.textSecondary} />}<T c={i.off ? C.textMuted : i.danger ? C.danger : undefined} style={{ flexShrink: 1 }}>{i.label}</T>
            </Pressable>
          ))}
        </ScrollView>
      </View>
    </View>
  );
}
/** The choices of a form's list on a phone: large rows from the bottom, the question on top. */
function Sheet({ title, items, close }: { title?: string; items: Exclude<MenuItem, false | null | undefined>[]; close: () => void }) {
  const i = useSafeAreaInsets(), { height } = useWindowDimensions();
  return (
    <View style={{ flex: 1, justifyContent: 'flex-end' }}>
      <Pressable aria-hidden tabIndex={-1} onPress={close} style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(20,24,33,0.45)' }]} />
      <View testID="sheet" role="menu" style={{ backgroundColor: C.surface, borderTopLeftRadius: R.xl, borderTopRightRadius: R.xl, maxHeight: height * 0.75, paddingBottom: i.bottom + 10 }}>
        <Row style={{ paddingLeft: 20, paddingRight: 8, paddingVertical: 8, borderBottomWidth: 1, borderColor: C.divider }}><View style={{ flex: 1 }}><T testID="sheetTitle" s={18} w={600} h>{title ?? ''}</T></View><IconBtn n="close" label={uiWords.close} onPress={close} /></Row>
        <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: 10, gap: 4 }}>
          {items.map((x, k) => (
            <Pressable key={k} role="menuitem" aria-selected={x.on} disabled={x.off} aria-disabled={x.off} onPress={() => { close(); act(x.onPress); }} style={({ pressed }) => [{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 54, paddingHorizontal: 14, paddingVertical: 8, borderRadius: R.md }, (pressed || x.on) && { backgroundColor: C.primarySoft }]}>
              <T s={16} w={x.on ? 600 : 400} c={x.off ? C.textMuted : x.on ? C.primaryDark : undefined} style={{ flex: 1 }}>{x.label}</T>{x.on && <Ic n="check" size={22} color={C.primary} />}
            </Pressable>
          ))}
        </ScrollView>
      </View>
    </View>
  );
}
/** Anything that opens a list of choices under it; `match` = the list of a form field. */
export function Menu({ items, children, disabled, label, title, match, style, testID }: { title?: string; items: MenuItem[]; children: ReactNode; disabled?: boolean; label?: string; match?: boolean; style?: StyleProp<ViewStyle>; testID?: string }) {
  const ref = useRef<React.ComponentRef<typeof View>>(null), list = items.filter((i) => !!i), phone = usePhone();
  const open = () => match && phone ? void openLayer((close) => <Sheet title={title} items={list} close={() => close()} />) : ref.current?.measureInWindow((x, y, w, h) => void openLayer((close) => <MenuCard at={{ x, y, w, h }} items={list} close={() => close()} match={match} />));
  return <Pressable ref={ref} testID={testID} role="button" aria-label={label} aria-haspopup="menu" disabled={disabled || !list.length} onPress={open} style={({ pressed }) => [pressed && { opacity: 0.7 }, style]}>{children}</Pressable>;
}
export const MoreMenu = ({ items, label = uiWords.more }: { items: MenuItem[]; label?: string }) => <Menu items={items} label={label} style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}><Ic n="more_vert" size={22} /></Menu>;

/** A list of choices from the bottom of the phone screen. */
export const sheet = (items: { label: string; icon: string; value: string }[]) =>
  openLayer<string>((close) => <SheetCard items={items} close={close} />);
function SheetCard({ items, close }: { items: { label: string; icon: string; value: string }[]; close: Close<string> }) {
  const b = useSafeAreaInsets().bottom;
  return (
    <View style={{ flex: 1, justifyContent: 'flex-end' }}>
      <Pressable aria-hidden onPress={() => close()} style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(20,24,33,0.45)' }]} />
      <View style={{ backgroundColor: C.surface, borderTopLeftRadius: 24, borderTopRightRadius: 24, paddingTop: 12, paddingBottom: b + 12 }}>
        <View style={{ alignSelf: 'center', width: 36, height: 4, borderRadius: 2, backgroundColor: C.hatch, marginBottom: 8 }} />
        {items.map((i) => <Pressable key={i.value} role="button" onPress={() => close(i.value)} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 18, paddingHorizontal: 24, minHeight: 56, backgroundColor: pressed ? C.primarySoft : undefined })}><Ic n={i.icon} size={24} color={C.textSecondary} /><T s={15}>{i.label}</T></Pressable>)}
      </View>
    </View>
  );
}
export function useMounted() { const m = useRef(true); useEffect(() => { m.current = true; return () => void (m.current = false); }, []); return m; }
export { txt };
