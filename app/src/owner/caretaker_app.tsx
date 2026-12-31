// P1-CTK-01, the caretaker's own app: take cash, read meters, see complaints. Everything on it comes from /caretaker/home, which holds no income or expenses.
import React, { useEffect, useState, type ReactNode } from 'react';
import { Image, Pressable, View } from 'react-native';
import { fmtDate, fmtPeriod, inr, num } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { isVoice, pickPhoto, openUrl, readQr, type Picked } from '../device';
import { Btn, Card, Chip, Col, EmptyState, IconTile, Initials, Line, Note, Row, T, Tile } from '../ui/base';
import { Art, type ArtName } from '../ui/art';
import { Field, FormDialog, Input, useForm } from '../ui/form';
import { D, Ic } from '../ui/icons';
import { LanguagePicker } from '../ui/language';
import { useLoad } from '../ui/loaded';
import { act, openDialog, toast } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { Page, Shell, type NavItem } from '../ui/shell';
import { C, productName, R, type Tone } from '../ui/theme';
import { StoredVoice } from '../ui/voice';
import { call } from '../ui/call';
import { BigNumber, cents, plain } from './meters';
import { paidDialog } from './paid';
import { amount, amountOf, complaintTone, Load, newKey, openPdf, Status, t, upload, useOwner } from './ui';

const link = async (key: string): Promise<string> => (await api.get('/caretaker/files', { key })).url;
/** One page: the same answer feeds all four, so moving between them never waits. */
function CaretakerPage({ title, children }: { title: string; children: (d: Rec, reload: () => Promise<void>) => ReactNode }) {
  const q = useLoad(() => api.get('/caretaker/home') as Promise<Rec>, 'caretaker', { keep: true }), { s, nav } = useOwner(), { path } = usePage(), d = q.data;
  const item = (icon: string, label: string, to: string, n = 0): NavItem => ({ d: icon, label, path: to, badge: n ? String(n) : null });
  const tabs = [item(D.home, t.navHome, '/'), item(D.payments, t.ckMoney, '/money', d?.flats.filter((f: Rec) => f.due > 0).length), item(D.bolt, t.ckMeters, '/meters', d ? unread(d).length : 0), item(D.complaints, t.navComplaints, '/complaints', d?.complaints.length)];
  return (
    <Shell brand={s.me?.organization?.brand ?? productName} logoUrl={s.me?.organization?.logoUrl} path={path} go={nav.go} title={title} menu={tabs} general={[{ d: D.logout, label: t.signOut, path: '#logout', onPress: s.signOut }]} phone={{ selected: tabs.findIndex((x) => x.path === path), tabs }}>
      <Load of={q}>{(x, reload) => <Page>{children(x, reload)}</Page>}</Load>
    </Shell>
  );
}
const unread = (d: Rec): Rec[] => d.flats.filter((f: Rec) => f.tenant && !f.readThisMonth);
const match = (q: string) => (f: Rec) => `${f.label} ${f.tenant ?? ''} ${f.property}`.toLowerCase().includes(q.trim().toLowerCase());
const where = (f: Rec) => [f.tenant, f.property].filter(Boolean).join(' · ');

function Home() {
  const { s, nav } = useOwner();
  const big = (art: ArtName, label: string, sub: string, to: string) => (
    <Pressable key={to} testID={'go' + to} role="button" aria-label={label} onPress={() => nav.go(to)} style={({ pressed }) => ({ flexGrow: 1, flexBasis: 260, flexDirection: 'row', alignItems: 'center', gap: 14, padding: 16, minHeight: 84, borderRadius: R.lg, borderWidth: 1.5, borderColor: C.border, backgroundColor: pressed ? C.primarySoft : C.surface })}>
      <Art pic={art} size={76} /><View style={{ flex: 1 }}><T s={18} w={600}>{label}</T><T s={14} c={C.textSecondary}>{sub}</T></View><Ic n="chevron_right" size={26} color={C.textMuted} />
    </Pressable>
  );
  return (
    <CaretakerPage title={t.hello((s.me?.name ?? '').split(' ')[0])}>{(d) => {
      const pay = d.flats.filter((f: Rec) => f.due > 0).length, left = unread(d).length, open = d.complaints.length;
      return (
        <>
          <Card hero><Row gap={8}><Col flex gap={4}><T c="rgba(255,255,255,0.8)">{t.ckTodayCash}</T><T s={34} w={600} c="#fff" lh={1.25} num testID="today">{inr(d.today.amount)}</T><T s={13} c="rgba(255,255,255,0.8)">{t.ckPayments(d.today.count)}</T></Col><Art pic="caretaker" size={104} style={{ marginVertical: -6 }} /></Row></Card>
          <Row wrap gap={12} style={{ alignItems: 'stretch' }}>
            {big('received', t.ckTakeMoney, pay ? t.ckFlatsToPay(pay) : t.ckEveryonePaid, '/money')}
            {big('meters', t.ckReadMeter, left ? t.ckMetersLeft(left) : t.mtrRoundDone, '/meters')}
            {big('complaints', t.navComplaints, open ? t.ckOpen(open) : t.ckNoComplaints, '/complaints')}
          </Row>
          <Card pad={0}>
            <View style={{ padding: 16, paddingBottom: 8 }}><T s={16} w={600}>{t.ckRecent}</T></View>
            {!d.payments.length && <View style={{ padding: 16, paddingTop: 0 }}><T c={C.textMuted}>{t.mtrNoneYet}</T></View>}
            {d.payments.map((p: Rec, i: number) => <View key={p.id}>{i > 0 && <Line />}<Tile pad={14} lead={<IconTile n="check" t="success" />} title={[p.flat, p.tenant].filter(Boolean).join(' · ')} sub={`${fmtDate(p.paidAt)} · ${p.receiptNo}`} trail={<T w={600}>{inr(p.amount)}</T>} onPress={() => openPdf(`/caretaker/payments/${p.id}/receipt`, p.receiptNo)} /></View>)}
          </Card>
          <Card gap={10}><Row gap={12}><Ic n="translate" size={22} color={C.primary} /><T>{t.language}</T></Row><LanguagePicker /></Card>
          <Btn kind="outlined" icon="logout" label={t.signOut} onPress={s.signOut} />
        </>
      );
    }}</CaretakerPage>
  );
}
function Search({ of, children }: { of: Rec[]; children: (list: Rec[]) => ReactNode }) {
  const [q, setQ] = useState(''), list = of.filter(match(q));
  return <>{of.length > 6 && <Input testID="search" placeholder={t.mtrSearch} aria-label={t.mtrSearch} value={q} onChange={setQ} suffix={<View style={{ paddingRight: 14 }}><Ic n="search" size={20} color={C.textMuted} /></View>} />}{q && !list.length ? <EmptyState icon="search_off" message={t.searchNoMatch(q)} /> : children(list)}</>;
}

function Money() {
  const take = async (f: Rec, reload: () => Promise<void>) => {
    const p = await openDialog<Rec>((close) => <Cash f={f} close={close} />);
    if (!p) return;
    await reload();
    await paidDialog({ id: p.id, receiptNo: p.receiptNo, amount: p.amount, what: p.what, name: f.tenant, phone: f.phone, flat: { number: f.label }, left: p.left, language: f.language, receipt: `/caretaker/payments/${p.id}/receipt` });
  };
  return (
    <CaretakerPage title={t.ckTakeMoney}>{(d, reload) => {
      const list = d.flats.filter((f: Rec) => f.due > 0);
      if (!list.length) return <EmptyState icon="task_alt" message={t.ckEveryonePaid} />;
      return (
        <Search of={list}>{(shown) => <Card pad={0}>{shown.map((f, i) => (
          <View key={f.id}>{i > 0 && <Line />}<Tile pad={14} testID={'cash-' + f.id} lead={<Initials name={f.tenant ?? f.label} size={44} />} title={<T s={16} w={600}>{f.label}</T>} sub={where(f)} trail={<Row gap={6}><T s={17} w={600} c={C.warning}>{inr(f.due)}</T><Ic n="chevron_right" color={C.textMuted} /></Row>} onPress={() => take(f, reload)} /></View>
        ))}</Card>}</Search>
      );
    }}</CaretakerPage>
  );
}
const billName = (b: Rec) => [b.period ? fmtPeriod(b.period) : t.enumLabel(b.kind), b.no].join(' · ');
function Cash({ f: flat, close }: { f: Rec; close: (v?: any) => void }) {
  const f = useForm({ amount: plain(cents(flat.due)) }), [key] = useState(newKey), now = cents(f.v.amount), due = cents(flat.due), left = due - now;
  const save = async () => ({ ...(await api.post('/caretaker/payments', { flatId: flat.id, amount: amountOf(f.v.amount) }, key)), what: flat.bills.map((b: Rec) => b.no).join(', ') });
  return (
    <FormDialog title={t.ckTakeMoney} close={close} f={f} save={save} saveLabel={now > 0 ? t.ckTook(inr(now / 100)) : t.save}>
      <Row gap={12}><Initials name={flat.tenant} size={46} /><Col flex><T s={18} w={600}>{flat.tenant}</T><T s={13} c={C.textMuted}>{[t.flatNo(flat.label), flat.property].join(' · ')}</T></Col></Row>
      <Col gap={6} style={{ padding: 14, borderRadius: R.md, backgroundColor: C.surfaceAlt }}>
        {flat.bills.map((b: Rec) => <Row key={b.no} gap={8}><T s={13} c={C.textSecondary} style={{ flex: 1 }}>{billName(b)}</T><T s={13}>{inr(b.balance, true)}</T></Row>)}
        <Row gap={8}><T w={600} style={{ flex: 1 }}>{t.toPay}</T><T w={600}>{inr(flat.due, true)}</T></Row>
      </Col>
      <Field f={f} k="amount" label={t.ckHowMuch} prefix="₹" inputMode="decimal" big rule={(v) => amount()(v) || (cents(v) > due && t.ckMoreThanDue(inr(flat.due, true)))} />
      {now > 0 && left >= 0 && <T testID="left" w={500} c={left ? C.warning : C.success}>{left ? t.ckLeft(inr(left / 100, true)) : t.nothingLeft}</T>}
    </FormDialog>
  );
}

function Meters() {
  return (
    <CaretakerPage title={t.ckReadMeter}>{(d, reload) => {
      const todo = unread(d), done = d.flats.filter((f: Rec) => f.readThisMonth);
      const open = async (f: Rec, photo?: Picked) => { const m = await openDialog<Rec>((close) => <Meter f={f} flats={d.flats} rate={d.rate} photo={photo} close={close} />); if (m) { toast(m.amount ? t.mtrBilled(inr(m.amount)) : t.mtrSaved); await reload(); } };
      /** The chooser must open inside the tap itself, or the browser blocks it. */
      const shoot = async (f: Rec) => { const p = await pickPhoto(true); if (p) void open(f, p); };
      const line = (f: Rec, i: number) => (
        <View key={f.id}>{i > 0 && <Line />}
          <Row gap={10} style={{ paddingRight: 12 }}>
            <View style={{ flex: 1 }}><Tile pad={14} testID={'meter-' + f.id} lead={<IconTile n={f.readThisMonth ? 'check' : 'bolt'} t={f.readThisMonth ? 'success' : 'warning'} size={44} />} title={<T s={16} w={600}>{f.label}</T>} sub={[f.tenant, f.lastReading == null ? t.mtrNever : t.mtrLastShort(f.lastReading, fmtDate(f.lastReadOn))].filter(Boolean).join(' · ')} onPress={() => open(f)} /></View>
            {!f.readThisMonth && <Pressable testID={'photo-' + f.id} role="button" aria-label={`${t.mtrPhoto} ${f.label}`} onPress={() => void act(() => shoot(f))} style={({ pressed }) => ({ width: 50, height: 50, borderRadius: 25, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primary, opacity: pressed ? 0.7 : 1 })}><Ic n="photo_camera" size={24} color="#fff" /></Pressable>}
          </Row>
        </View>
      );
      return (
        <>
          {todo.length ? <Search of={todo}>{(list) => <Card pad={0}>{list.map(line)}</Card>}</Search> : <EmptyState icon="task_alt" art="meters" message={t.mtrAllDone} />}
          {done.length > 0 && <><T s={14} w={600} c={C.textMuted}>{`${t.mtrRead} (${done.length})`}</T><Card pad={0}>{done.map(line)}</Card></>}
        </>
      );
    }}</CaretakerPage>
  );
}
/** Photo → number (checked by the caretaker) → today's reading. The price is the owner's, and only a changed meter needs the owner. */
function Meter({ f: flat, flats, rate, photo, close }: { f: Rec; flats: Rec[]; rate: number | null; photo?: Picked; close: (v?: any) => void }) {
  const f = useForm({ reading: '' }), [busy, setBusy] = useState(!!photo), [got, setGot] = useState<{ key: string | null; reading: number | null; note: string } | null>(null);
  useEffect(() => {
    if (!photo) return;
    let here = true;
    void (async () => {
      let key: string | null = null, reading: number | null = null, note = t.mtrNotRead;
      try {
        const [k, qr] = await Promise.all([upload('meters', photo), readQr(photo).catch(() => null)]);
        key = k;
        const a = await api.post('/caretaker/meter-readings/scan', { fileKey: k, qr }), other = a.flatId && a.flatId !== flat.id && flats.find((x) => x.id === a.flatId);
        reading = a.reading; note = other ? t.ckOtherFlat(other.label) : ({ NOT_READ: t.mtrNotRead, NOT_KWH: t.mtrNotKwh, NOT_SURE: t.mtrNotSure } as Rec)[a.problem] ?? t.mtrCheck;
      } catch { /* the number can still be typed */ }
      if (!here) return;
      if (reading !== null) f.set({ reading: String(reading) });
      setGot({ key, reading, note }); setBusy(false);
    })();
    return () => { here = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps
  const now = cents(f.v.reading), before = flat.lastReading == null ? NaN : cents(flat.lastReading), used = now - before, bill = flat.tenant && used > 0 && rate ? Math.round((used * cents(rate)) / 100) : 0;
  const save = () => api.post('/caretaker/meter-readings', { flatId: flat.id, reading: amountOf(f.v.reading), photoKey: got?.key ?? null, aiReading: got?.reading ?? null });
  return (
    <FormDialog title={t.ckReadMeter} width={480} close={close} f={f} save={save} off={busy} saveLabel={t.mtrSaveReading}>
      <Row gap={12}><IconTile n="bolt" size={46} t="warning" /><Col flex><T s={18} w={600}>{t.flatNo(flat.label)}</T><T s={13} c={C.textMuted}>{where(flat)}</T></Col></Row>
      {photo?.uri && <Image source={{ uri: photo.uri }} resizeMode="contain" aria-label={t.mtrSeePhoto} style={{ width: '100%', height: 190, borderRadius: R.md, backgroundColor: C.surfaceAlt }} />}
      {busy ? <T center c={C.textMuted}>{t.mtrReading}</T> : got && <Note icon="info_outline" t={got.note === t.mtrCheck ? 'primary' : 'warning'}>{got.note}</Note>}
      <BigNumber f={f} rule={(x) => amount(true)(x) || (cents(x) < before && t.ckTooLow)} auto={!photo} />
      <T center s={13} c={C.textMuted}>{flat.lastReading == null ? t.mtrNever : t.mtrLast(flat.lastReading, fmtDate(flat.lastReadOn))}</T>
      {used >= 0 && <Col testID="sum" gap={2} style={{ padding: 16, borderRadius: R.lg, backgroundColor: C.primarySoft, alignItems: 'center' }}><T s={24} w={600} c={C.primaryDark}>{t.mtrUnits(plain(used))}</T>{bill > 0 && <T c={C.textSecondary}>{inr(bill / 100, true)}</T>}</Col>}
    </FormDialog>
  );
}

function Complaints() {
  const urgent = (p: string): Tone => (p === 'URGENT' || p === 'HIGH' ? 'danger' : 'neutral');
  return (
    <CaretakerPage title={t.navComplaints}>{(d) => (!d.complaints.length ? <EmptyState icon="task_alt" art="complaints" message={t.ckNoComplaints} /> : d.complaints.map((c: Rec) => (
      <Card key={c.id} testID={'complaint-' + c.id} gap={12}>
        <Row gap={8} wrap><Status s={c.status} tone={complaintTone} />{urgent(c.priority) === 'danger' && <Chip label={t.enumLabel(c.priority)} t="danger" />}<View style={{ flex: 1 }} /><T s={13} c={C.textMuted}>{fmtDate(c.createdAt)}</T></Row>
        <Col gap={4}><T s={17} w={600}>{c.title}</T>{!!c.description && <T c={C.textSecondary}>{c.description}</T>}{!!c.preferredVisit && <T s={13} c={C.textMuted}>{`${t.preferredVisit}: ${c.preferredVisit}`}</T>}</Col>
        {c.fileKeys.filter((k: string) => isVoice(k)).map((k: string) => <StoredVoice key={k} words={t.voice} link={() => link(k)} />)}
        {c.fileKeys.some((k: string) => !isVoice(k)) && <Row wrap gap={8}>{c.fileKeys.filter((k: string) => !isVoice(k)).map((k: string, i: number) => <Btn key={k} small kind="outlined" icon="image_outlined" label={`${t.photo} ${i + 1}`} onPress={async () => openUrl(await link(k))} />)}</Row>}
        <Line />
        <Row gap={10}><Col flex><T w={600}>{c.flat ? t.flatNo(c.flat) : c.property}</T><T s={13} c={C.textMuted}>{[c.tenant, c.flat && c.property].filter(Boolean).join(' · ')}</T></Col>{!!c.phone && <Btn small icon="call_outlined" label={t.callTip} onPress={() => call(c.phone, c.tenant ?? '', t)} />}</Row>
      </Card>
    )))}</CaretakerPage>
  );
}
export const caretakerPages = { '/': () => <Home />, '/money': () => <Money />, '/meters': () => <Meters />, '/complaints': () => <Complaints /> };
