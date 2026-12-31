// Ports of ui_kit/lib/src/{app_shell,phone}.dart: sidebar and top bar on websites, title bar and bottom tabs on phones.
import React, { Children, createContext, Fragment, isValidElement, useContext, useState, type ReactNode } from 'react';
import { Image, KeyboardAvoidingView, Pressable, RefreshControl, ScrollView, TextInput, useWindowDimensions, View, type StyleProp, type ViewStyle } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { uiWords } from '../core/lang';
import { initials } from '../core/format';
import { IconBtn, Row, T } from './base';
import { D, Ic, LineIcon } from './icons';
import { act, Menu, openLayer, type MenuItem } from './overlay';
import { Scroller } from './scroller';
import { C, FONT, heroBg, isWeb, R, usePhone } from './theme';

export type NavItem = { d: string; label: string; path: string; badge?: string | null; onPress?: () => unknown };
export type PhoneNav = { tabs: NavItem[]; selected: number; onBack?: (() => void) | null; actions?: ReactNode; /** The large + in the middle of the tabs. */ plus?: { label: string; onPress: () => unknown }; /** Before the title. */ lead?: ReactNode };
export type ShellProps = {
  brand: string; logoUrl?: string | null; menu: NavItem[]; general?: NavItem[]; generalLabel?: string; path: string; go: (path: string) => void; title: string; subtitle?: string | null; children: ReactNode;
  actions?: ReactNode; topBar?: ReactNode; promo?: ReactNode; largeTitle?: boolean; back?: { label: string; onPress: () => void } | null; phone?: PhoneNav; fab?: ReactNode; /** Phones: the page's main buttons, above the tabs where the thumb is. */ bottom?: ReactNode;
};
const active = (i: NavItem, path: string) => (i.path === '/' ? path === '/' : path === i.path || path.startsWith(i.path + '/'));

function SideItem({ i, on, go }: { i: NavItem; on: boolean; go: (p: string) => void }) {
  return (
    <View style={{ marginBottom: 4 }}>
      <Pressable role="link" aria-current={on ? 'page' : undefined} onPress={() => void (i.onPress ? act(i.onPress) : go(i.path))}
        style={({ hovered, pressed }: any) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 14, paddingVertical: 10, borderRadius: 12, backgroundColor: on || hovered || pressed ? C.primarySoft : undefined })}>
        <LineIcon d={i.d} color={on ? C.primary : C.textSecondary} />
        <T w={on ? 500 : 400} c={on ? C.text : C.textSecondary} style={{ flex: 1 }}>{i.label}</T>
        {i.badge && <View style={{ paddingHorizontal: 7, paddingVertical: 2, borderRadius: 99, backgroundColor: C.navy }}><T s={10} w={600} c="#fff">{i.badge}</T></View>}
      </Pressable>
      {on && <View style={{ position: 'absolute', left: -16, top: 8, bottom: 8, width: 4, borderTopRightRadius: 4, borderBottomRightRadius: 4, backgroundColor: C.primary }} />}
    </View>
  );
}
/** The owner's logo; none or a broken link shows the house. */
function Mark({ url }: { url?: string | null }) {
  const [bad, setBad] = useState(false);
  if (url && !bad) return <Image testID="brandLogo" source={{ uri: url }} onError={() => setBad(true)} resizeMode="contain" style={{ width: 38, height: 38, borderRadius: 12 }} />;
  return <View style={{ width: 38, height: 38, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primary }}><LineIcon d={D.house} size={22} color="#fff" stroke={1.8} /></View>;
}
const Section = ({ label, top = 0 }: { label: string; top?: number }) => <T s={11} w={500} ls={1} c={C.textMuted} style={{ paddingHorizontal: 14, paddingTop: top, paddingBottom: 6 }}>{label}</T>;
function Sidebar({ p, go }: { p: ShellProps; go: (path: string) => void }) {
  return (
    <View role="navigation" style={{ width: 260, backgroundColor: C.surface, borderRadius: R.xl, flexShrink: 0 }}>
      <ScrollView contentContainerStyle={{ paddingHorizontal: 16, paddingVertical: 24 }}>
        <Pressable role="link" onPress={() => go('/')} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, paddingHorizontal: 8, paddingBottom: 22 }}>
          <Mark url={p.logoUrl} /><T s={20} w={600} ls={-0.3} max={2} lh={1.25} style={{ flex: 1 }}>{p.brand}</T>
        </Pressable>
        <Section label={uiWords.menu.toUpperCase()} />
        {p.menu.map((i) => <SideItem key={i.path} i={i} on={active(i, p.path)} go={go} />)}
        {!!p.general?.length && <Section label={p.generalLabel ?? uiWords.general} top={18} />}
        {p.general?.map((i) => <SideItem key={i.path} i={i} on={active(i, p.path)} go={go} />)}
        {p.promo && <View style={{ marginTop: 24 }}>{p.promo}</View>}
      </ScrollView>
    </View>
  );
}
function MenuButton({ p }: { p: ShellProps }) {
  const i = useSafeAreaInsets();
  const open = () => openLayer((close) => {
    const inner = { ...p, general: p.general?.map((g) => (g.onPress ? { ...g, onPress: () => { close(); return g.onPress!(); } } : g)) };
    return (
      <View style={{ flex: 1, flexDirection: 'row', backgroundColor: 'rgba(20,24,33,0.45)' }}>
        <View style={{ width: 292, flexDirection: 'row', padding: 16, paddingTop: 16 + i.top, paddingBottom: 16 + i.bottom, backgroundColor: C.frame }}><Sidebar p={inner} go={(x) => { close(); p.go(x); }} /></View>
        <Pressable aria-label={uiWords.close} style={{ flex: 1 }} onPress={() => close()} />
      </View>
    );
  });
  return <View style={{ borderRadius: 22, backgroundColor: C.surface }}><IconBtn n="menu" label={uiWords.menu} onPress={() => void open()} /></View>;
}

/** Websites: sidebar (a drawer below 1024 px), top bar, white page panel. Phones: title bar and bottom tabs. */
export function Shell(p: ShellProps) {
  const { width } = useWindowDimensions(), i = useSafeAreaInsets(), phone = usePhone();
  if (phone && p.phone) return <PhoneFrame p={p} nav={p.phone} />;
  const drawer = width < 1024, narrow = width < 700, g = narrow ? 8 : 16, side = narrow ? 16 : 28;
  return (
    <View style={{ flex: 1, flexDirection: 'row', gap: g, backgroundColor: C.frame, padding: g, paddingTop: g + i.top, paddingBottom: g + i.bottom }}>
      {!drawer && <Sidebar p={p} go={p.go} />}
      <View style={{ flex: 1, minWidth: 0, gap: 16, maxWidth: width > 1920 ? 1600 : undefined }}>
        {p.topBar && (drawer ? <Row gap={12}><MenuButton p={p} /><View style={{ flex: 1, minWidth: 0 }}>{p.topBar}</View></Row> : p.topBar)}
        <View role="main" style={{ flex: 1, backgroundColor: C.surface, borderRadius: R.panel, overflow: 'hidden' }}>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', alignItems: 'flex-end', columnGap: 16, rowGap: 12, paddingHorizontal: side, paddingTop: narrow ? 18 : 28, paddingBottom: 20 }}>
            <View style={{ flexShrink: 1 }}>
              {p.back && <T s={13} w={500} c={C.link} onPress={p.back.onPress} style={{ marginBottom: 8 }}>{p.back.label}</T>}
              <Row>{drawer && !p.topBar && <MenuButton p={p} />}<T s={narrow ? 26 : p.largeTitle ? 34 : 32} w={600} ls={-0.6} lh={1.2} h style={{ flexShrink: 1 }}>{p.title}</T></Row>
              {p.subtitle && <T c={C.textMuted} style={{ marginTop: 4 }}>{p.subtitle}</T>}
            </View>
            {p.actions && <Row wrap gap={10}>{p.actions}</Row>}
          </View>
          <View style={{ flex: 1 }}>{p.children}</View>
          {p.fab && <View style={{ position: 'absolute', right: 24, bottom: 24 }}>{p.fab}</View>}
        </View>
      </View>
    </View>
  );
}
function PhoneFrame({ p, nav }: { p: ShellProps; nav: PhoneNav }) {
  const i = useSafeAreaInsets(), b = p.bottom, main = Children.toArray(isValidElement<{ children?: ReactNode }>(b) && b.type === Fragment ? b.props.children : b);
  return (
    <View style={{ flex: 1, backgroundColor: C.frame, paddingTop: i.top, paddingLeft: i.left, paddingRight: i.right }}>
      <Row style={{ minHeight: 62, paddingLeft: nav.onBack ? 4 : 16, paddingRight: 6 }}>
        {nav.lead && <View style={{ marginRight: 12 }}>{nav.lead}</View>}
        {nav.onBack && <IconBtn n="arrow_back" label={uiWords.back} onPress={nav.onBack} />}
        <View style={{ flex: 1 }}><T s={19} w={600} lh={1.2} max={2} h>{p.title}</T></View>{nav.actions}
      </Row>
      <KeyboardAvoidingView behavior="padding" enabled={!isWeb} style={{ flex: 1 }}>
        {(p.subtitle || p.actions) && <Row wrap between gap={10} style={{ paddingHorizontal: 16, paddingTop: 10, paddingBottom: 6 }}>{p.subtitle && <T s={13} c={C.textMuted}>{p.subtitle}</T>}{p.actions}</Row>}
        <View style={{ flex: 1 }}>{p.children}{p.fab && <View style={{ position: 'absolute', right: 16, bottom: 16 }}>{p.fab}</View>}</View>
      </KeyboardAvoidingView>
      {main.length > 0 && <Row testID="mainButtons" gap={10} style={{ paddingHorizontal: 16, paddingVertical: 10, alignItems: 'stretch' }}>{main.map((x, k) => <View key={k} style={{ flex: 1, minWidth: 0 }}>{x}</View>)}</Row>}
      <View role="tablist" style={{ flexDirection: 'row', alignItems: 'center', paddingHorizontal: 4, paddingTop: 6, paddingBottom: i.bottom + 6, backgroundColor: C.surface, borderTopLeftRadius: 22, borderTopRightRadius: 22, boxShadow: '0 -6px 20px rgba(14,40,26,0.08)' }}>
        {nav.tabs.map((t, k) => {
          const on = k === nav.selected, c = on ? C.primary : C.textSecondary;
          return (
            <Fragment key={t.path}>
              {nav.plus && k === nav.tabs.length / 2 && (
                <Pressable testID="plus" role="button" aria-label={nav.plus.label} onPress={() => void act(nav.plus!.onPress)} style={({ pressed }) => ({ width: 60, height: 60, marginHorizontal: 4, marginTop: -22, borderRadius: 30, borderWidth: 4, borderColor: C.frame, alignItems: 'center', justifyContent: 'center', ...heroBg, opacity: pressed ? 0.85 : 1 })}><Ic n="add" size={30} color="#fff" /></Pressable>
              )}
              <Pressable role="tab" aria-selected={on} aria-label={t.badge ? `${t.label}, ${t.badge}` : t.label} onPress={() => p.go(t.path)} style={{ flex: 1, minHeight: 54, alignItems: 'center', justifyContent: 'center' }}>
                <View style={{ paddingHorizontal: 14, paddingVertical: 3, borderRadius: 99, backgroundColor: on ? C.primarySoft : undefined }}><View><LineIcon d={t.d} size={24} color={c} />{t.badge && <Badge n={t.badge} />}</View></View>
                <T s={12} c={c} w={on ? 600 : 400} max={1} style={{ marginTop: 2 }}>{t.label}</T>
              </Pressable>
            </Fragment>
          );
        })}
      </View>
    </View>
  );
}
export const Badge = ({ n }: { n: string }) => <View style={{ position: 'absolute', left: 14, top: -5, minWidth: 16, height: 16, borderRadius: 8, paddingHorizontal: 4, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primary }}><T s={10} w={600} c="#fff" lh={1.3}>{n}</T></View>;
/** Bell for the phone's title bar. */
export const Bell = ({ n, label, onPress }: { n: number; label: string; onPress: () => void }) => <IconBtn label={label} onPress={onPress}><View><LineIcon d={D.bell} size={24} />{n > 0 && <Badge n={String(n)} />}</View></IconBtn>;

/** Lets the page pull to refresh (phones). */
export const Reload = createContext<(() => Promise<void>) | null>(null);
/** The scrolling content of a page. */
export function Page({ children, gap = 16, max, style }: { children: ReactNode; gap?: number; max?: number; style?: StyleProp<ViewStyle> }) {
  const phone = usePhone(), reload = useContext(Reload), [busy, setBusy] = useState(false);
  const refresh = async () => { setBusy(true); await reload!().catch(() => {}); setBusy(false); };
  return (
    <Scroller style={{ flex: 1 }} refreshControl={reload && phone && !isWeb ? <RefreshControl refreshing={busy} colors={[C.primary]} onRefresh={refresh} /> : undefined}
      contentContainerStyle={{ paddingHorizontal: phone ? 16 : 28, paddingTop: phone ? 8 : 0, paddingBottom: phone ? 24 : 28 }}>
      <View style={[{ gap, width: '100%', maxWidth: phone ? undefined : max }, style]}>{children}</View>
    </Scroller>
  );
}

type TopBarProps = { name: string; role: string; hint?: string; onSearch?: (q: string) => unknown; property?: ReactNode; onMessages?: () => void; onNotifications?: () => void; unread?: boolean; menu: MenuItem[] };
export function TopBar({ name, role, hint = 'Search flat, tenant or invoice', onSearch, property, onMessages, onNotifications, unread, menu }: TopBarProps) {
  const [w, setW] = useState(1000), [q, setQ] = useState(''), small = w < 760, ref = React.useRef<React.ComponentRef<typeof TextInput>>(null), search = !!onSearch;
  React.useEffect(() => {
    if (!isWeb || !search) return;
    const key = (e: KeyboardEvent) => { if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); ref.current?.focus(); } };
    window.addEventListener('keydown', key);
    return () => window.removeEventListener('keydown', key);
  }, [search]);
  const round = (d: string, label: string, onPress?: () => void, dot?: boolean) => (
    <Pressable role="button" aria-label={label} onPress={onPress} style={{ width: 40, height: 40, borderRadius: 20, borderWidth: 1, borderColor: C.inputBorder, alignItems: 'center', justifyContent: 'center' }}>
      <LineIcon d={d} size={18} stroke={1.6} />{dot && <View style={{ position: 'absolute', top: 8, right: 9, width: 9, height: 9, borderRadius: 5, borderWidth: 1.5, borderColor: '#fff', backgroundColor: C.primary }} />}
    </Pressable>
  );
  return (
    <View onLayout={(e) => setW(e.nativeEvent.layout.width)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 20, paddingVertical: 14, borderRadius: R.xl, backgroundColor: C.surface }}>
      {search && (
        <Row gap={10} style={{ flex: 3, maxWidth: 360, minWidth: 0, height: 42, paddingHorizontal: 16, borderRadius: 99, backgroundColor: C.surfaceAlt }}>
          <LineIcon d={D.search} size={18} color={C.textMuted} stroke={1.8} />
          <TextInput ref={ref} value={q} onChangeText={setQ} aria-label={hint} placeholder={hint} placeholderTextColor={C.textMuted} onSubmitEditing={() => void act(() => onSearch!(q))} returnKeyType="search"
            style={[{ flex: 1, minWidth: 0, fontFamily: FONT[400], fontSize: 13, color: C.text, padding: 0 }, isWeb && ({ outlineStyle: 'none' } as any)]} />
          {!small && isWeb && <View style={{ paddingHorizontal: 8, paddingVertical: 2, borderRadius: 6, backgroundColor: C.border }}><T s={11} c={C.textLabel}>Ctrl K</T></View>}
        </Row>
      )}
      <View style={{ flex: 1 }} />
      {!small && property}{!small && round(D.mail, uiWords.messages, onMessages)}{round(D.bell, unread ? uiWords.unread : uiWords.notifications, onNotifications, unread)}
      <Menu items={menu} label={name} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
        <View style={{ width: 42, height: 42, borderRadius: 21, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primaryMuted }}><T s={15} w={600} c={C.navy}>{initials(name)}</T></View>
        {!small && <View><T w={600} lh={1.25}>{name}</T><T s={12} c={C.textMuted} lh={1.25}>{role}</T></View>}
      </Menu>
    </View>
  );
}
/** Grey pill: filters and small actions. With `items` it opens a list. */
export function Pill({ label, onPress, d, n, items, h = 38, dropdown, testID }: { label: string; onPress?: () => unknown; d?: string; n?: string; items?: MenuItem[]; h?: number; dropdown?: boolean; testID?: string }) {
  const st: ViewStyle = { minHeight: h, flexDirection: 'row', alignItems: 'center', gap: 8, paddingHorizontal: 14, borderRadius: 99, backgroundColor: C.chip, maxWidth: 320 };
  const body = <>{d && <LineIcon d={d} size={16} stroke={1.8} />}{n && <Ic n={n} size={16} />}<T s={13} max={1} style={{ flexShrink: 1 }}>{label}</T>{(items || dropdown) && <LineIcon d={D.chevronDown} size={14} stroke={2} />}</>;
  if (items) return <Menu testID={testID} items={items} label={label} style={st}>{body}</Menu>;
  return <Pressable testID={testID} role="button" disabled={!onPress} onPress={() => void act(onPress!)} style={({ pressed }) => [st, pressed && { opacity: 0.7 }]}>{body}</Pressable>;
}
export function Promo({ title, body, action, onAction, eyebrow }: { title: string; body: string; action: string; onAction: () => unknown; eyebrow?: string }) {
  return (
    <View style={{ padding: 20, borderRadius: R.lg, backgroundColor: C.navy }}>
      {eyebrow ? <T s={12} c={C.navyMuted}>{eyebrow}</T> : <View style={{ width: 34, height: 34, borderRadius: 17, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primaryMuted }}><LineIcon d={D.phone} size={18} color={C.navy} stroke={1.8} /></View>}
      <T s={16} w={600} c="#fff" style={{ marginTop: eyebrow ? 6 : 12 }}>{title}</T><T s={12} c={C.navyMuted} style={{ marginTop: 6 }}>{body}</T>
      <Pressable role="button" onPress={() => void act(onAction)} style={({ pressed }) => ({ marginTop: 16, padding: 10, borderRadius: 99, backgroundColor: C.primaryMuted, opacity: pressed ? 0.8 : 1 })}><T s={13} w={600} c={C.navy} center>{action}</T></Pressable>
    </View>
  );
}

/** Width of the white page panel, its padding included. */
export function usePanel() {
  const { width: w } = useWindowDimensions();
  return w < 700 ? w : Math.min(w - 32 - (w >= 1024 ? 276 : 0), w > 1920 ? 1600 : 1e9);
}
/** Side by side (equal heights) when there is room, else one under the other. */
export function Split({ children, flex, wide, gap = 20, top }: { children: ReactNode; flex: number[]; wide: boolean; gap?: number; top?: boolean }) {
  const all = React.Children.toArray(children);
  return <View style={{ flexDirection: wide ? 'row' : 'column', gap, alignItems: wide && top ? 'flex-start' : 'stretch' }}>{all.map((c, i) => <View key={i} style={wide ? { flex: flex[i], minWidth: 0 } : undefined}>{c}</View>)}</View>;
}
