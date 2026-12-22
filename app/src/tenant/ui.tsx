// Port of resident_app/lib/screens/widgets.dart: page frame, language, file helpers, status colours.
import React, { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { errorWords } from '../core/errors';
import { fmtPeriod, phoneLabel } from '../core/format';
import type { Nav } from '../core/nav';
import { prefs } from '../core/prefs';
import { Store, use } from '../core/store';
import { mimeOf, openUrl, pickFile, saveBytes, words } from '../device';
import { en, hi, mr } from '../l10n/tenant';
import { Card, T, Tile } from '../ui/base';
import { Loaded, type Loading } from '../ui/loaded';
import { D } from '../ui/icons';
import { act, toast } from '../ui/overlay';
import { useNav, usePage } from '../ui/routes';
import { Bell, Page, Pill, Promo, Shell, TopBar } from '../ui/shell';
import { C, productName, usePhone, type Tone } from '../ui/theme';
import { db, rows, type Rec, type TenantSession } from './session';

export type Texts = typeof en;
export type Lang = 'en' | 'hi' | 'mr';
const TEXTS: Record<Lang, Texts> = { en, hi, mr };
const isLang = (v: unknown): v is Lang => v === 'en' || v === 'hi' || v === 'mr';
class Language extends Store {
  code: Lang = 'en';
  get t() { return TEXTS[this.code]; }
  set(code: Lang, save = true) {
    this.code = code;
    errorWords.offline = this.t.offline; errorWords.generic = this.t.genericError;
    Object.assign(words, FILE_WORDS[code]);
    if (save) void prefs.set('locale', code);
    this.changed();
  }
  /** The saved language, else the phone's or browser's own. */
  async init() {
    const saved = await prefs.get('locale'), own = Intl.DateTimeFormat().resolvedOptions().locale?.slice(0, 2);
    this.set(isLang(saved) ? saved : isLang(own) ? own : 'en', false);
  }
}
const FILE_WORDS = {
  en: { camera: 'Take a photo', gallery: 'Choose from gallery', file: 'Choose a file', noApp: 'No app on this phone can open this.' },
  hi: { camera: 'फ़ोटो लें', gallery: 'गैलरी से चुनें', file: 'फ़ाइल चुनें', noApp: 'इसे खोलने के लिए फ़ोन में कोई ऐप नहीं है।' },
  mr: { camera: 'फोटो काढा', gallery: 'गॅलरीतून निवडा', file: 'फाइल निवडा', noApp: 'हे उघडण्यासाठी फोनमध्ये कोणतेही अ‍ॅप नाही.' },
};
export const lang = new Language();
export const useT = (): Texts => use(lang).t;

export const TenantCtx = createContext<TenantSession>(null as any);
export function useTenant(): { s: TenantSession; t: Texts; nav: Nav } { return { s: use(useContext(TenantCtx)), t: useT(), nav: useNav() }; }
export function useOwner(): Rec | null {
  const { s } = useTenant(), [o, setO] = useState<Rec | null>(null);
  useEffect(() => { let on = true; void s.owner().then((v) => on && setO(v)); return () => void (on = false); }, [s]);
  return o;
}

/** MOB-03: where a phone's back button goes when nothing was opened on top of another page; null on Home. */
export function parentOf(path: string): string | null {
  if (path === '/') return null;
  if (['/bills', '/complaints', '/notices', '/more', '/notifications'].includes(path)) return '/';
  if (path === '/payments' || path === '/pay') return '/bills';
  return path.slice(0, path.lastIndexOf('/')) || '/';
}
const TAB: Record<string, number> = { bills: 1, payments: 1, pay: 1, complaints: 2, notices: 3, more: 4 };
async function search(s: TenantSession, t: Texts, nav: Nav, q: string) {
  q = q.trim();
  if (!q) return;
  const like = `%${q.replace(/[%_,()]/g, '')}%`;
  const [b, p, n] = await Promise.all([
    rows(db.from('invoices').select('id').eq('occupant_id', s.occupantId).ilike('invoice_no', like).limit(1)),
    rows(db.from('payments').select('id').eq('occupant_id', s.occupantId).ilike('receipt_no', like).limit(1)),
    rows(db.from('notices').select('id').ilike('title', like).limit(1)),
  ]);
  if (b.length) nav.go('/bills/' + b[0].id); else if (p.length) nav.go('/payments'); else if (n.length) nav.go('/notices'); else toast(t.searchNoMatch(q));
}

export type FrameProps = { title: string; children: ReactNode; subtitle?: string | null; actions?: ReactNode; fab?: ReactNode; wide?: boolean; back?: { label: string; onPress: () => void } };
/** Page frame: menu, top bar, "Your owner" card; on phones the title bar and the five tabs. */
export function Frame({ title, children, subtitle, actions, fab, wide, back }: FrameProps) {
  const { s, t, nav } = useTenant(), { path, first } = usePage(), o = useOwner(), c = s.counts;
  const n = (v: number) => (v > 0 ? String(v) : null), flat = s.flat ? s.flatLabel(s.flat).split(' · ')[0] : null, due = n(s.agreementDue ? 1 : 0);
  const tab = { d: D.notices, label: t.navNotices, path: '/notices', badge: n(c.notices) }, comp = { d: D.complaints, label: t.navComplaints, path: '/complaints', badge: n(c.complaints) }, bills = { d: D.invoices, label: t.navBills, path: '/bills', badge: n(c.bills) };
  return (
    <Shell brand={s.me?.organization?.brand ?? productName} logoUrl={s.me?.organization?.logoUrl} path={path} go={nav.go} title={title} subtitle={subtitle} largeTitle={wide} back={back} actions={actions} fab={fab} generalLabel={t.myAccount.toUpperCase()}
      phone={{
        selected: TAB[path.split('/')[1]] ?? 0, tabs: [{ d: D.home, label: t.navHome, path: '/' }, bills, comp, tab, { d: D.dashboard, label: t.navMore, path: '/more', badge: due }],
        onBack: ['/', '/bills', '/complaints', '/notices', '/more'].includes(path) && first ? null : () => void nav.back(),
        actions: path !== '/notifications' && <Bell n={s.unread} label={t.notifications} onPress={() => nav.push('/notifications')} />,
      }}
      menu={[{ d: D.dashboard, label: t.dashboard, path: '/' }, bills, { d: D.payments, label: t.navPayments, path: '/payments' }, comp, tab]}
      general={[
        { d: D.file, label: t.myLease, path: '/more/lease' }, { d: D.file, label: t.documents, path: '/more/documents' }, { d: D.occupants, label: t.navFamily, path: '/more/family' },
        ...(s.isPrimary ? [{ d: D.file, label: t.policeVerification, path: '/more/police' }, { d: D.file, label: t.rentAgreement, path: '/more/agreement', badge: due }] : []),
        { d: D.settings, label: t.profileSettings, path: '/more/profile' }, { d: D.logout, label: t.logout, path: '#logout', onPress: s.signOut },
      ]}
      promo={<Promo eyebrow={t.yourOwner} title={o?.name ?? o?.organization ?? t.owner} action={t.raiseComplaint} onAction={() => nav.go('/complaints/new')}
        body={!o?.name ? (flat ?? '') : o.phone ? t.ownerPhoneLine(o.organization, phoneLabel(o.phone)) : o.organization} />}
      topBar={<TopBar name={s.me?.name ?? s.signedInAs} role={flat ? `${t.residentRole} · ${flat}` : t.residentRole} hint={t.searchResident} onSearch={(q) => search(s, t, nav, q)} onMessages={() => nav.go('/complaints')} onNotifications={() => nav.go('/notifications')} unread={s.unread > 0}
        property={s.flats.length > 1 ? <Pill h={40} label={s.flatLabel(s.flat)} items={s.flats.map((f) => ({ label: s.flatLabel(f), on: f.flat_id === s.flatId, onPress: () => s.selectFlat(f.flat_id) }))} /> : s.flats.length ? <Pill h={40} label={s.flatLabel(s.flat)} /> : undefined}
        menu={[{ label: t.profileSettings, onPress: () => nav.go('/more/profile') }, { label: t.navMore, onPress: () => nav.go('/more') }, { label: t.signOut, onPress: s.signOut }]} />}>
      {children}
    </Shell>
  );
}
/** A page that loads something: its frame also shows while loading and on an error. */
export function LoadedPage<X>({ of, title, children }: { of: Loading<X>; title: string; children: (d: X, reload: () => Promise<void>) => ReactNode }) {
  return <Loaded of={of} retry={useT().retry} frame={(x) => <Frame title={title}>{x}</Frame>}>{children}</Loaded>;
}
/** Content of a page that is not a wide one. */
export const Narrow = ({ children, gap = 12 }: { children: ReactNode; gap?: number }) => <Page max={860} gap={gap}>{children}</Page>;

/** A PDF of our server, opened on the screen. */
export const openPdf = async (s: TenantSession, path: string, name: string) => saveBytes(`${name}.pdf`, await s.api.getBytes(path), 'application/pdf', true);
/** Picks a file and stores it with a signed URL from our server. Errors are shown; null when nothing was stored. */
export async function pickAndUpload(api: TenantSession['api'], kind: string, imagesOnly = false): Promise<{ key: string; name: string } | null> {
  let out: { key: string; name: string } | null = null;
  await act(async () => {
    const f = await pickFile(imagesOnly ? '.jpg,.jpeg,.png' : '.pdf,.jpg,.jpeg,.png');
    if (f) out = await store(api, kind, f);
  });
  return out;
}
export async function store(api: TenantSession['api'], kind: string, f: { name: string; bytes: Uint8Array }) {
  const type = /\.(pdf|png|webm|m4a|ogg|mp3)$/i.test(f.name) ? mimeOf(f.name) : 'image/jpeg', u = await api.post('/files/upload-url', { kind, contentType: type, size: f.bytes.length });
  await api.putToStorage(u.url, f.bytes, type);
  return { key: u.key as string, name: f.name };
}
export const storedLink = async (s: TenantSession, key: string): Promise<string> => (await s.api.get('/resident/files', { key })).url;
export const openStored = async (s: TenantSession, key: string) => openUrl(await storedLink(s, key));
/** 🎤 (P1-VOICE-01): what was said, as text. */
export const speak = async (s: TenantSession, p: { name: string; bytes: Uint8Array }): Promise<string> => (await s.api.postFile('/speech/text', p.name, p.bytes)).text;

export const invoiceTone = (s: string): Tone => (s === 'PAID' ? 'success' : s === 'OVERDUE' ? 'danger' : s === 'CANCELLED' ? 'neutral' : 'warning');
export const complaintTone = (s: string): Tone => (s === 'OPEN' || s === 'REOPENED' ? 'warning' : s === 'IN_PROGRESS' ? 'primary' : s === 'RESOLVED' || s === 'CLOSED' ? 'success' : 'neutral');
export const docTone = (s: string): Tone => (s === 'APPROVED' ? 'success' : s === 'REJECTED' ? 'danger' : 'warning');
/** A bill's name: its month, or (a one-time charge without one) its first line's description. */
export const billTitle = (b: Rec): string => (b.period ? fmtPeriod(b.period) : b.invoice_items?.[0]?.description ?? b.invoice_no ?? '');

/** A card row with a status: at the right, on phones under the text, so a long name keeps its width. */
export function StatusTile({ icon, title, sub, status, action, onPress }: { icon: string; title: string; sub?: string | null; status?: ReactNode; action?: ReactNode; onPress?: () => unknown }) {
  const phone = usePhone();
  return <Card pad={phone ? 10 : 12}><Tile icon={icon} title={title} onPress={onPress} sub={phone && status ? <>{sub ? <Sub>{sub}</Sub> : null}{status}</> : sub || undefined} trail={<>{!phone && status}{action}</>} /></Card>;
}
const Sub = ({ children }: { children: string }) => <T s={13} c={C.textMuted} style={{ marginBottom: 6 }}>{children}</T>;
