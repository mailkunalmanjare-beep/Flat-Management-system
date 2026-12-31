// Ports of admin_web/lib/screens/{shell,common,announcement_banner}.dart: page frame, sidebar counts, search, file helpers, status colours.
import React, { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { ApiFailure } from '../core/api';
import { inr, num } from '../core/format';
import { lang, LANGUAGES, type Lang } from '../core/lang';
import type { MonthState, Rec } from '../core/money';
import type { Nav } from '../core/nav';
import { api, db, rows, type AppSession } from '../core/session';
import { Store, use } from '../core/store';
import { mimeOf, openUrl, pickFile, saveBytes, type Picked as PickedFile, smaller } from '../device';
import t, { TEXTS, type Texts } from '../l10n/owner';
import { Initials, Btn, Chip, Col, IconBtn, IconTile, Row, T } from '../ui/base';
import { call } from '../ui/call';
import { PillTabs, type TrackerLabels } from '../ui/data';
import { Input, SelectField, type FormState } from '../ui/form';
import { D, Ic } from '../ui/icons';
import { Loaded, type Loading } from '../ui/loaded';
import { act, confirm, Dialog, openDialog, toast } from '../ui/overlay';
import { useNav, usePage } from '../ui/routes';
import { Page, Pill, Promo, Shell, TopBar, type NavItem } from '../ui/shell';
import { C, productName, R, usePhone, type Tone } from '../ui/theme';

import { openQuick } from './quick';

export { t };
export const OwnerCtx = createContext<AppSession>(null as any);
export function useOwner(): { s: AppSession; nav: Nav } { return { s: use(useContext(OwnerCtx)), nav: useNav() }; }

/** The property picked in the top bar (null = all). Pages that filter by property listen to it. */
class Picked extends Store { id: string | null = null; set(id: string | null) { this.id = id; this.changed(); } }
export const selectedProperty = new Picked();

const MAIN = ['/flats', '/properties', '/invoices', '/payments', '/more'];
/** MOB-03: where a phone's back button goes when nothing was opened on top of another page; null on Home. */
export function parentOf(path: string): string | null {
  if (path === '/') return null;
  if (path.startsWith('/room-photos/')) return '/flats';
  if (MAIN.includes(path) || ['/late', '/leases-ending', '/collection', '/complaints'].includes(path)) return '/';
  return path.lastIndexOf('/') > 0 ? path.slice(0, path.lastIndexOf('/')) : '/more';
}

/** Sidebar counts and the property list, refreshed at most once a minute and after every write. */
class Counts extends Store {
  overdue = 0; complaints = 0; police = 0; agreements = 0; proofs = 0;
  properties: Rec[] = [];
  /** P1-NOT-07: messages to tenants go in `language`, or in the tenant's own (by phone number). Loaded ahead, because a browser blocks a WhatsApp window that opens after waiting. */
  language: Lang = 'en'; languages: Record<string, Lang> = {};
  /** P1-CTK-01: the names of the caretakers, also of those who left, to say who took a payment. */
  takers: Record<string, string> = {};
  /** The texts for a message to this number. */
  texts(phone?: string | null, chosen?: Lang | '' | null): Texts { return TEXTS[chosen || this.languages[phone ?? ''] || this.language]; }
  private at = 0; private run = 0; private who = '';
  reset() { this.run++; Object.assign(this, { overdue: 0, complaints: 0, police: 0, agreements: 0, proofs: 0, properties: [], language: 'en', languages: {}, takers: {}, at: 0 }); selectedProperty.id = null; }
  async load(who = this.who, fresh = false) {
    if (who !== this.who) { this.reset(); this.who = who; }
    if (!fresh && Date.now() - this.at < 60000) return;
    this.at = Date.now();
    const run = ++this.run, n = async (q: PromiseLike<{ count: number | null; error: any }>) => { const r = await q; if (r.error) throw r.error; return r.count ?? 0; };
    const head = (table: string) => db.from(table).select('id', { count: 'exact', head: true });
    try {
      const [overdue, complaints, police, agreements, proofs, properties, settings, own, takers] = await Promise.all([
        n(head('invoices').eq('status', 'OVERDUE')), n(head('complaints').in('status', ['OPEN', 'IN_PROGRESS', 'REOPENED']).is('deleted_at', null)),
        n(head('police_verifications').eq('status', 'APPROVED').is('owner_seen_at', null)), // ADR-043: certificates not downloaded yet
        n(head('rent_agreements').neq('status', 'WAITING_TENANT').is('owner_seen_at', null)), // ADR-044: changed since the owner last looked
        n(head('payment_proofs').eq('status', 'PENDING')), rows(db.from('properties').select('id,name').is('deleted_at', null).order('name')),
        rows(db.from('org_settings').select('message_language').limit(1)), rows(db.from('occupants').select('phone,message_language').in('message_language', LANGUAGES.map((l) => l.value)).eq('status', 'ACTIVE').is('deleted_at', null)),
        rows(db.from('users').select('id,name').eq('role', 'CARETAKER')),
      ]);
      if (run === this.run) { Object.assign(this, { overdue, complaints, police, agreements, proofs, properties, language: settings[0]?.message_language ?? 'en', languages: Object.fromEntries(own.map((o) => [o.phone, o.message_language])), takers: Object.fromEntries(takers.map((u) => [u.id, u.name])) }); this.changed(); }
    } catch { if (run === this.run) this.at = 0; } // again on the next page
  }
}
export const counts = new Counts();
/** After a write: the sidebar counts may have changed. */
export const refreshCounts = () => void counts.load(undefined, true);
/** Runs a write (its error is shown); true when it succeeded. */
export const write = (f: () => Promise<unknown>) => act(async () => { await f(); refreshCounts(); });
export const ask = (message: string, action: string) => confirm({ title: action, body: message, ok: action, cancel: t.cancel, danger: true });

async function search(nav: Nav, q: string) {
  q = q.trim();
  if (!q) return;
  const like = `%${q.replace(/[%_,()]/g, '')}%`;
  const [f, o, i] = await Promise.all([
    rows(db.from('flats').select('id').ilike('number', like).is('deleted_at', null).limit(1)), rows(db.from('occupants').select('flat_id').ilike('name', like).is('deleted_at', null).limit(1)),
    rows(db.from('invoices').select('id').ilike('invoice_no', like).limit(1)),
  ]);
  if (f.length) nav.push('/flats/' + f[0].id); else if (o.length) nav.push('/flats/' + o[0].flat_id); else if (i.length) nav.push('/invoices/' + i[0].id); else toast(t.searchNoMatch(q));
}
/** Phones have no search box in a top bar: the same search in a small dialog. */
const askSearch = (nav: Nav) => void openDialog((close) => <SearchDialog close={close} go={(q) => search(nav, q)} />);
function SearchDialog({ close, go }: { close: () => void; go: (q: string) => Promise<void> }) {
  const [q, setQ] = useState(''), run = async () => { await go(q); close(); };
  return <Dialog small title={t.search} close={close} actions={[{ label: t.cancel, kind: 'text', onPress: close }, { label: t.search, onPress: run }]}><Input testID="searchText" label={t.searchHint} value={q} onChange={setQ} autoFocus returnKeyType="search" enter={() => act(run)} /></Dialog>;
}
export const help = () => void openDialog((close) => <Dialog small title={t.navHelp} close={() => close()} actions={[{ label: t.ok, onPress: () => close() }]}>{t.helpBody}</Dialog>);

/** P1-OPS-08 (ADR-041): the operator's live announcements, minus the closed ones; read once per 5 minutes. */
class Announcements extends Store {
  list: Rec[] = []; private at = 0; private who = '';
  async load(who: string) {
    if (who === this.who && Date.now() - this.at < 300000) return;
    if (who !== this.who) this.list = [];
    this.who = who; this.at = Date.now();
    try {
      const [a, d] = await Promise.all([rows(db.from('announcements').select('id, message').order('starts_at')), rows(db.from('announcement_dismissals').select('announcement_id'))]);
      const gone = new Set(d.map((x) => x.announcement_id));
      this.list = a.filter((x) => !gone.has(x.id)); this.changed();
    } catch { this.at = 0; } // a banner is never worth an error page
  }
  close(id: string) { this.list = this.list.filter((x) => x.id !== id); this.changed(); void api.post(`/announcements/${id}/dismiss`).catch(() => {}); }
}
const news = new Announcements();
function Banner() {
  const n = use(news), phone = usePhone();
  if (!n.list.length) return null;
  return (
    <Col gap={12} style={{ paddingHorizontal: phone ? 16 : 28, paddingTop: phone ? 8 : 0, paddingBottom: 12 }}>
      {n.list.map((a) => <Row key={a.id} testID={'announcement-' + a.id} gap={12} style={{ backgroundColor: C.primarySoft, borderRadius: R.md, paddingLeft: 16, paddingRight: 6, paddingVertical: 4 }}><Ic n="campaign_outlined" size={22} color={C.primary} /><View style={{ flex: 1 }}><T>{a.message}</T></View><IconBtn n="close" size={18} label={t.close} onPress={() => n.close(a.id)} /></Row>)}
    </Col>
  );
}

const badge = (n: number) => (n > 0 ? String(n) : null);
const roleName = (r = '') => ({ SUPER_ADMIN: t.roleSuperAdmin, OWNER_ADMIN: t.roleOwnerAdmin, STAFF: t.roleStaff } as Record<string, string>)[r] ?? r;
const TAB: Record<string, number> = { '': 0, flats: 1, properties: 1, invoices: 2, payments: 2, late: 0, 'leases-ending': 0, collection: 0 };
export type FrameProps = { title: string; children: ReactNode; subtitle?: string | null; actions?: ReactNode; wide?: boolean };
/** A page opened with ?add=1 (from the + or Home) opens its form once; the address is then cleaned, so a refresh does not open it again. */
export function useAddNow(ready: boolean, add: () => Promise<unknown>) {
  const { nav } = useOwner(), { path, query } = usePage(), asked = useRef(false);
  useEffect(() => {
    if (query.add !== '1' || !ready || asked.current) return;
    asked.current = true;
    const here = nav.full;
    void add().then(() => { if (nav.full === here) nav.replace(path); });
  }, [ready, query.add]); // eslint-disable-line react-hooks/exhaustive-deps
}
/** Sidebar + top bar + page panel around every signed-in page; title bar and tabs on phones. */
export function Frame({ title, children, subtitle, actions, wide }: FrameProps) {
  const { s, nav } = useOwner(), { path, first } = usePage(), c = use(counts), sel = use(selectedProperty), phone = usePhone(), up = parentOf(path);
  useEffect(() => { void counts.load(s.userId); void news.load(s.userId); }, [s.userId, path]);
  // two lists that belong to one tab
  const pair = path === '/flats' || path === '/properties' ? { paths: ['/flats', '/properties'], labels: [t.navFlats, t.navProperties], n: [null, null] } : path === '/invoices' || path === '/payments' ? { paths: ['/invoices', '/payments'], labels: [t.navInvoices, t.navPayments], n: [null, badge(c.proofs)] } : null;
  const item = (d: string, label: string, to: string, n = 0): NavItem => ({ d, label, path: to, badge: badge(n) });
  return (
    <Shell brand={s.me?.organization?.brand ?? productName} logoUrl={s.me?.organization?.logoUrl} path={path} go={nav.go} title={title} subtitle={subtitle} largeTitle={wide} actions={phone ? undefined : actions} bottom={phone ? actions : undefined}
      phone={{
        selected: TAB[path.split('/')[1]] ?? 3, plus: { label: t.quickTitle, onPress: () => openQuick(nav) }, lead: path === '/' ? <Initials name={s.me?.name ?? '?'} size={42} /> : undefined,
        tabs: [item(D.home, t.navHome, '/'), item(D.flats, t.navFlats, '/flats'), item(D.invoices, t.navBills, '/invoices', c.proofs), item(D.dashboard, t.moreActions, '/more', c.complaints + c.police + c.agreements)],
        onBack: up === null || (first && MAIN.includes(path)) ? null : () => void nav.back(), // a main tab has no back arrow
        actions: <IconBtn d={D.search} size={24} label={t.search} onPress={() => askSearch(nav)} />,
      }}
      menu={[
        item(D.dashboard, t.navDashboard, '/'), item(D.properties, t.navProperties, '/properties'), item(D.flats, t.navFlats, '/flats'), item(D.occupants, t.navOccupants, '/occupants'), item(D.invoices, t.navInvoices, '/invoices', c.overdue), item(D.payments, t.navPayments, '/payments'), item(D.bolt, t.navMeters, '/meters'),
        item(D.expenses, t.navExpenses, '/expenses'), item(D.complaints, t.navComplaints, '/complaints', c.complaints), item(D.notices, t.navNotices, '/notices'), item(D.file, t.policeVerification, '/police', c.police), item(D.file, t.rentAgreement, '/agreements', c.agreements), item(D.reports, t.navReports, '/reports'), item(D.person, t.navCaretakers, '/caretakers'),
      ]}
      general={[item(D.settings, t.navSettings, '/settings'), { d: D.help, label: t.navHelp, path: '#help', onPress: help }, { d: D.logout, label: t.signOut, path: '#logout', onPress: s.signOut }]}
      promo={<Promo title={t.promoTitle} body={t.promoBody} action={t.promoAction} onAction={() => nav.go('/residents')} />}
      topBar={<TopBar name={s.me?.name ?? ''} role={roleName(s.me?.role ?? undefined)} hint={t.searchHint} onSearch={(q) => search(nav, q)} onMessages={() => nav.go('/notices')} onNotifications={() => nav.go('/complaints')} unread={c.complaints > 0}
        property={c.properties.length ? <Pill h={40} label={c.properties.find((p) => p.id === sel.id)?.name ?? t.allProperties} items={[{ label: t.allProperties, on: !sel.id, onPress: () => sel.set(null) }, ...c.properties.map((p) => ({ label: p.name, on: p.id === sel.id, onPress: () => sel.set(p.id) }))]} /> : undefined}
        menu={[...LANGUAGES.map((l) => ({ label: l.label, on: l.value === lang.code, onPress: () => lang.set(l.value) })), { label: t.security, onPress: () => nav.go('/security') }, { label: t.signOut, onPress: s.signOut }]} />}>
      <View style={{ flex: 1 }}>
        <Banner />
        {phone && pair && <View style={{ paddingHorizontal: 16, paddingTop: 8, paddingBottom: 8 }}><PillTabs labels={pair.labels} counts={pair.n} selected={pair.paths.indexOf(path)} onSelect={(i) => nav.go(pair.paths[i])} /></View>}
        <View style={{ flex: 1 }}>{children}</View>
      </View>
    </Shell>
  );
}
/** Spinner, error with Try again, or the content. `title` = the whole page is loaded: the menu also shows while loading. */
export function Load<X>({ of, title, children }: { of: Loading<X>; title?: string; children: (d: X, reload: () => Promise<void>) => ReactNode }) {
  return <Loaded of={of} retry={t.retry} frame={title === undefined ? undefined : (x) => <Frame title={title}>{x}</Frame>}>{children}</Loaded>;
}
export { Page };

// ---- small pieces ----
/** A filter of `w` on large screens, the whole line on phones; `half` ones share a line there when they fit. */
export function Filter({ w, half, children }: { w: number; half?: boolean; children: ReactNode }) {
  const phone = usePhone();
  return <View style={phone ? { flexGrow: 1, flexBasis: half ? 150 : '100%' } : { width: w }}>{children}</View>;
}
export const Filters = ({ children }: { children: ReactNode }) => <Row wrap gap={12} style={{ alignItems: 'flex-start', marginTop: 2 }}>{children}</Row>;
/** A detail page's buttons: in the header on large screens, on phones a block inside the page that scrolls away with it. */
export function PhoneActions({ children }: { children: ReactNode }) { return usePhone() ? <Row wrap gap={8}>{children}</Row> : null; }
export function useActions(a: ReactNode) { return usePhone() ? undefined : a; }
/** Fields side by side; on phones under each other. */
export function FieldRow({ children, gap = 12 }: { children: ReactNode; gap?: number }) {
  const phone = usePhone();
  return <View style={{ flexDirection: phone ? 'column' : 'row', gap: phone ? 18 : gap }}>{React.Children.toArray(children).map((c, i) => <View key={i} style={phone ? undefined : { flex: 1, minWidth: 0 }}>{c}</View>)}</View>;
}
/** A list row with chips, amounts or buttons: at the right where there is room, else under the text. */
export function ExtrasTile({ icon, title, sub, note, extras, onPress, testID }: { icon: ReactNode; title: string; sub?: string | null; note?: string; extras?: ReactNode; onPress?: () => unknown; testID?: string }) {
  const phone = usePhone(), [w, setW] = useState(999), under = phone || w < 420;
  const text = <><T s={under ? 15 : 14} w={under ? 400 : 500}>{title}</T>{!!sub && <T s={13} c={C.textMuted}>{sub}</T>}{!!note && <T s={13}>{note}</T>}</>;
  // the buttons stay outside the pressable text: one tap does one thing
  return (
    <View testID={testID} onLayout={(e) => setW(e.nativeEvent.layout.width)} style={{ flexDirection: 'row', gap: 12, paddingVertical: 10, alignItems: under ? 'flex-start' : 'center' }}>
      {typeof icon === 'string' ? <IconTile n={icon} /> : icon}
      <View style={{ flex: 1, minWidth: 0 }}>{onPress ? <Btn kind="text" onPress={onPress} style={{ paddingHorizontal: 0, paddingVertical: 2, borderRadius: 8, justifyContent: 'flex-start', minHeight: 44 }}><View style={{ flex: 1 }}>{text}</View></Btn> : text}{under && extras && <Row wrap gap={8} style={{ paddingTop: 6 }}>{extras}</Row>}</View>
      {!under && extras && <Row gap={8}>{extras}</Row>}
    </View>
  );
}
export function Section({ title, children }: { title: string; children?: ReactNode }) {
  const phone = usePhone();
  return <View style={{ flexDirection: phone ? 'column' : 'row', gap: 8, alignItems: phone ? 'flex-start' : 'center', paddingTop: 8 }}><View style={{ flex: phone ? undefined : 1 }}><T s={18} w={600} h>{title}</T></View>{children && <Row wrap gap={8}>{children}</Row>}</View>;
}
/** A label over its value; several side by side in <Facts>. */
export const Fact = ({ label, value, c }: { label: string; value: string; c?: string }) => <View style={{ minWidth: 130, flexGrow: 1, flexBasis: 130, maxWidth: 240 }}><T s={13} c={C.textMuted}>{label}</T><T s={16} w={600} c={c}>{value}</T></View>;
export const Facts = ({ children }: { children: ReactNode }) => <Row wrap top style={{ columnGap: 24, rowGap: 14 }}>{children}</Row>;
/** Call + WhatsApp buttons. WhatsApp opens a chat with `message` typed in, in the tenant's language; the owner presses send there. */
/** Writes the message with the texts of the tenant's language. */
export type Message = (m: Texts) => string;
export const whatsapp = (phone: string, message: Message, language?: Lang) => openUrl(`https://wa.me/${phone.replace('+', '')}?text=${encodeURIComponent(message(counts.texts(phone, language)))}`);
export function ContactButtons({ phone, name, message, onContact }: { phone?: string | null; name: string; message: Message; onContact?: () => void }) {
  if (!phone) return null;
  return <Row><IconBtn n="call_outlined" color={C.success} label={t.callTip} onPress={() => { onContact?.(); return call(phone, name, t); }} /><IconBtn n="chat_outlined" color={C.primary} label={t.whatsappTip} onPress={() => { onContact?.(); return whatsapp(phone, message); }} /></Row>;
}

/** Two large buttons, for phones. */
export const BigContact = ({ phone, name, message, onContact }: { phone: string; name: string; message: Message; onContact?: () => void }) => (
  <Row gap={10}>
    <Btn style={{ flex: 1 }} icon="call_outlined" label={t.callTip} onPress={() => { onContact?.(); return call(phone, name, t); }} />
    <Btn style={{ flex: 1, borderColor: C.success, paddingHorizontal: 10 }} kind="outlined" onPress={() => { onContact?.(); return whatsapp(phone, message); }}><Ic n="chat_outlined" size={18} color={C.success} /><T s={14} w={500} c={C.success}>{t.whatsappWord}</T></Btn>
  </Row>
);
/** A row that opens something: picture, plain words, arrow. */
export const Go = ({ icon, label, sub, value, onPress }: { icon: string; label: string; sub?: string; value?: string; onPress: () => unknown }) => (
  <Pressable role="button" onPress={() => void act(onPress)} style={({ pressed }) => ({ minHeight: 54, flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 14, paddingVertical: sub ? 10 : 0, opacity: pressed ? 0.7 : 1 })}>
    <Ic n={icon} size={22} color={C.primary} /><View style={{ flex: 1 }}><T w={sub ? 500 : undefined}>{label}</T>{sub && <T s={13} c={C.textMuted}>{sub}</T>}</View>{value && <T w={600}>{value}</T>}<Ic n="chevron_right" color={C.textMuted} />
  </Pressable>
);

// ---- rules and formats ----
export const required = (v: unknown) => (v == null || !String(v).trim()) && t.required;
export const amountOf = (v: string) => v.replaceAll(',', '').trim(); // a plain decimal string, so money stays exact
export const amount = (zero = false) => (v: string) => { const a = amountOf(v ?? ''), n = Number(a); return (!a || !Number.isFinite(n) || n < 0 || (!zero && n === 0)) && t.invalidAmount; };
export const options = (values: string[]) => values.map((v) => ({ value: v, label: t.enumLabel(v) }));
/** One random key per user action, sent as Idempotency-Key. */
export const newKey = () => Array.from({ length: 32 }, () => Math.floor(Math.random() * 16).toString(16)).join('');
/** "A-101" from a flats row with blocks(name). */
export const flatLabel = (f?: Rec | null): string => (!f ? '—' : f.blocks?.name ? `${f.blocks.name}-${f.number}` : f.number);
/** "A-101 · Green Park". */
export const flatWhere = (f?: Rec | null): string => [flatLabel(f), f?.properties?.name].filter(Boolean).join(' · ');
export function depositLabel(d?: Rec | null): string {
  if (!d) return '—';
  return d.status !== 'PENDING' && num(d.received) >= num(d.amount) ? t.enumLabel(d.status) : t.depositState(inr(d.received), inr(d.amount));
}
/** PostgREST returns a 1:1 relation as an object, a 1:n one as a list. */
export const one = (v: any): Rec | null => (Array.isArray(v) ? (v[0] ?? null) : (v ?? null));

export const invoiceTone = (s: string): Tone => (s === 'PAID' ? 'success' : s === 'OVERDUE' ? 'danger' : s === 'CANCELLED' ? 'neutral' : 'warning');
export const complaintTone = (s: string): Tone => (({ OPEN: 'warning', IN_PROGRESS: 'info', RESOLVED: 'success', REOPENED: 'danger' }) as Record<string, Tone>)[s] ?? 'neutral';
export const messageTone = (s: string): Tone => (({ SENT: 'info', DELIVERED: 'success', FAILED: 'danger' }) as Record<string, Tone>)[s] ?? 'neutral';
export const flatTone = (s: string): Tone => (s === 'OCCUPIED' ? 'success' : s === 'MAINTENANCE' ? 'warning' : 'neutral');
export const Status = ({ s, tone }: { s: string; tone: (s: string) => Tone }) => <Chip label={t.enumLabel(s)} t={tone(s)} />;
export const monthWord = (s: MonthState) => ({ paid: t.trkStPaid, partPaid: t.trkStPart, notPaid: t.trkStNotPaid, overdue: t.trkStOverdue, upcoming: t.trkStUpcoming, noBill: t.trkStNoBill })[s];
export const trackerLabels = (): TrackerLabels => ({ month: t.trkMonth, billed: t.trkBilled, paid: t.trkPaid, balance: t.trkBalance, dueDate: t.trkDue, paidOn: t.trkPaidOn, status: t.trkStatus, receipt: t.trkReceipt, late: t.trkLate, state: monthWord });

// ---- files ----
export const openPdf = async (path: string, name: string) => saveBytes(`${name}.pdf`, await api.getBytes(path), 'application/pdf', true);
/** Picks a file and stores it with a signed URL. Errors are shown; null when nothing was stored. */
export async function pickAndUpload(kind: string, { images = false, max = 0, tooLarge = '' } = {}): Promise<{ key: string; name: string } | null> {
  let out: { key: string; name: string } | null = null;
  await act(async () => {
    const got = await pickFile(images ? '.jpg,.jpeg,.png' : '.pdf,.jpg,.jpeg,.png');
    if (!got) return;
    const f = await smaller(got);
    if (max && f.bytes.length > max) throw new ApiFailure('FILE_TOO_LARGE', tooLarge);
    out = { key: await upload(kind, f), name: f.name };
  });
  return out;
}
/** Stores a picked file with a signed URL; its key. */
export async function upload(kind: string, f: PickedFile): Promise<string> {
  const type = /\.(pdf|png|webm|m4a|ogg|mp3)$/i.test(f.name) ? mimeOf(f.name) : 'image/jpeg', u = await api.post('/files/upload-url', { kind, contentType: type, size: f.bytes.length });
  await api.putToStorage(u.url, f.bytes, type);
  return u.key;
}
export const storedLink = async (key: string): Promise<string> => (await api.get('/files/download-url', { key })).url;
export const openStored = async (key: string) => openUrl(await storedLink(key));
/** 🎤 (P1-VOICE-01): what was said, as text. */
export const speak = async (p: PickedFile): Promise<string> => (await api.postFile('/speech/text', p.name, p.bytes)).text;
/** Saves a stored file instead of showing it. */
export const downloadStored = async (key: string, name: string) => { const { url } = await api.get('/files/download-url', { key }); await openUrl(`${url}${url.includes('?') ? '&' : '?'}download=${encodeURIComponent(name)}`); };
/** Reads what a dialog needs before it opens; a failure is shown and gives undefined. */
export async function fetched<X>(f: () => Promise<X>): Promise<X | undefined> { let r: X | undefined; await act(async () => { r = await f(); }); return r; }
/** Every live flat with its property and block, for pickers. */
export const allFlats = () => rows(db.from('flats').select('id,number,status,area_sqft,property_id,blocks(name),properties(name)').is('deleted_at', null).order('number'));
export const liveProperties = () => rows(db.from('properties').select('id,name').is('deleted_at', null).order('name'));
export const flatOptions = (flats: Rec[]) => flats.map((x) => ({ value: x.id as string, label: `${x.properties?.name} · ${flatLabel(x)}` }));
export const FlatField = ({ f, flats, onChange }: { f: FormState<any>; flats: Rec[]; onChange?: (id: string | null) => void }) => <SelectField<string | null> f={f} k="flat" label={t.flat} options={flatOptions(flats)} onChange={onChange} rule={(v) => !v && t.required} />;
