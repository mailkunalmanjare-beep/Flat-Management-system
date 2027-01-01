// Light bills (P3-OPR-06, ADR-049): photograph a flat's electricity meter with its sticker; units × price becomes the tenant's bill.
import React, { useEffect, useRef, useState, type ReactNode } from 'react';
import { Image, Pressable, TextInput, View } from 'react-native';
import { addDays, fmtDate, fmtPeriod, inr, isoMonth, monthName, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { errorText } from '../core/errors';
import { api, db, row, rows } from '../core/session';
import { use } from '../core/store';
import { openUrl, pickPhoto, readQr, type Picked } from '../device';
import { Art } from '../ui/art';
import { Btn, Card, Col, EmptyState, IconBtn, IconTile, Line, Note, Row, T } from '../ui/base';
import { MonthBars } from '../ui/data';
import { Bind, Check, DateField, Field, FormDialog, Input, Select, useForm, type FormState } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { act, Dialog, openDialog } from '../ui/overlay';
import { C, FONT, R, usePhone } from '../ui/theme';
import { recordPaymentDialog } from './billing_dialogs';
import { amount, amountOf, ask, ContactButtons, counts, FieldRow, FlatField, flatLabel, flatWhere, Frame, Go, invoiceTone, Load, openPdf, openStored, Page, refreshCounts, selectedProperty, Status, t, upload, write } from './ui';

/** Hundredths, so units and money stay exact; NaN while the text is no number. */
export const cents = (v: unknown) => (String(v ?? '').trim() === '' ? NaN : Math.round(Number(amountOf(String(v))) * 100));
export const plain = (hundredths: number) => String(hundredths / 100);
const unit = (rate: unknown) => inr(rate, true).replace(/\.00$/, '');

async function load() {
  const [flats, leases, settings, properties] = await Promise.all([
    // the newest readings of each flat
    rows(db.from('flats').select('id,number,status,property_id,blocks(name),properties(name),meter_readings(id,reading,units,amount,read_on,invoices(id,invoice_no,status,total,amount_paid,occupant_id))').is('deleted_at', null).order('number')
      .is('meter_readings.deleted_at', null).order('created_at', { referencedTable: 'meter_readings', ascending: false }).limit(6, { referencedTable: 'meter_readings' })),
    rows(db.from('leases').select('flat_id,start_date,occupants(name,phone)').eq('status', 'ACTIVE').is('deleted_at', null)), row(db.from('org_settings').select('electricity_rate').single()),
    rows(db.from('properties').select('id,name,main_meter,main_meter_readings(id,reading,units,read_on)').is('deleted_at', null).is('main_meter_readings.deleted_at', null)
      .order('created_at', { referencedTable: 'main_meter_readings', ascending: false }).limit(2, { referencedTable: 'main_meter_readings' })),
  ]);
  const lease = new Map(leases.map((l) => [l.flat_id, l]));
  return { rate: settings?.electricity_rate as number | null, mains: properties.filter((p) => p.main_meter), flats: flats.map((f): Rec => ({ ...f, last: f.meter_readings?.[0] ?? null, lease: lease.get(f.id) ?? null, due: (f.meter_readings ?? []).reduce((n: number, r: Rec) => n + owed(r.invoices), 0) })) };
}
const owed = (i?: Rec | null) => (i && ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(i.status) ? num(i.total) - num(i.amount_paid) : 0);
/** What this flat uses in a month, from its earlier readings; 0 = not known yet. */
const usualUnits = (f?: Rec) => { const u = ((f?.meter_readings ?? []) as Rec[]).map((r) => num(r.units)).filter((n) => n > 0); return u.length ? u.reduce((a, b) => a + b, 0) / u.length : 0; };
type View4 = 'todo' | 'done' | 'due' | 'empty';

export function MetersScreen() {
  const q = useLoad(load, 'meters', { keep: true }), photo = useRef<(() => unknown) | null>(null);
  return <Frame title={t.navMeters} actions={q.data?.flats.length ? <Btn testID="meterPhoto" icon="photo_camera" label={t.mtrPhoto} onPress={() => photo.current?.()} /> : undefined}><Load of={q}>{(d, reload) => <Meters {...d} reload={reload} camera={photo} />}</Load></Frame>;
}
function Meters({ flats: all, rate, mains, reload, camera }: { flats: Rec[]; rate: number | null; mains: Rec[]; reload: () => Promise<void>; /** The page's main button is outside this list. */ camera: { current: (() => unknown) | null } }) {
  const property = use(selectedProperty).id, flats = all.filter((f) => !property || f.property_id === property), [tab, setTab] = useState<View4>('todo'), [q, setQ] = useState('');
  const month = isoMonth(new Date()), read = (f: Rec) => !!f.last?.read_on.startsWith(month), lived = flats.filter((f) => f.lease);
  const lists: Record<View4, Rec[]> = { todo: lived.filter((f) => !read(f)), done: lived.filter(read), due: flats.filter((f) => f.due > 0), empty: flats.filter((f) => !f.lease) };
  const shown = lived.length || tab !== 'todo' ? tab : 'empty', words = q.trim().toLowerCase(), list = lists[shown].filter((f) => !words || `${flatWhere(f)} ${f.lease?.occupants?.name ?? ''}`.toLowerCase().includes(words));
  // what the screen shows now, for a round that goes on from one meter to the next
  const now = useRef({ all, rate, lists }); now.current = { all, rate, lists };

  const open = async (x: { photo?: Picked; flat?: string }) => {
    const saved = await openDialog<Rec | 'old'>((close) => <Reading {...x} flats={now.current.all} rate={now.current.rate} close={close} />);
    if (!saved) return;
    if (saved === 'old') return history(now.current.all.find((f) => f.id === x.flat)!);
    refreshCounts(); await reload();
    const left = now.current.lists.todo.filter((f) => f.id !== saved.flat.id), next = left[0];
    await openDialog((close) => <Saved m={saved} left={left.length} next={next} close={() => close()} go={() => { close(); return x.photo ? photo() : void open({ flat: next.id }); }} />);
  };
  /** The chooser must open inside the tap itself, or the browser blocks it. */
  const photo = async () => { const p = await pickPhoto(true); if (p) void open({ photo: p }); };
  camera.current = photo;
  const history = async (f: Rec): Promise<void> => { if ((await openDialog<string>((close) => <History f={f} close={close} changed={reload} />)) === 'type') await open({ flat: f.id }); };
  const takeMoney = async (f: Rec) => { const bills = (f.meter_readings as Rec[]).map((r) => r.invoices).filter((i) => owed(i) > 0); if (await recordPaymentDialog(bills[bills.length - 1])) await reload(); }; // the oldest bill first
  const setRate = async () => { if (await openDialog((close) => <Rate rate={rate} close={close} />)) await reload(); };
  const stickers = () => stickersDialog(all, property);
  if (!all.length) return <Page><EmptyState icon="bolt" message={t.mtrNoFlats} /></Page>;

  const billed = flats.flatMap((f) => (f.meter_readings ?? []) as Rec[]).filter((r) => r.read_on.startsWith(month)).reduce((n, r) => n + num(r.amount), 0), due = lists.due.reduce((n, f) => n + f.due, 0);
  const count = (v: View4, label: string, color: string, money = 0) => <Count testID={'show-' + v} n={lists[v].length} label={label} color={color} money={money} on={shown === v} onPress={() => setTab(v)} />;
  const groups = [...new Set(list.map((f) => f.properties?.name as string))], ready = all.some((f) => f.last) && !!rate;
  return (
    <Page gap={16}>
      {ready ? <Round month={fmtPeriod(month)} done={lists.done.length} of={lived.length} /> : (
        <Card gap={4}>
          <T s={16} w={600}>{t.mtrStart}</T>
          <Step n={1} ok={!!rate} title={t.mtrStep1} sub={rate ? t.mtrRateValue(unit(rate)) : t.mtrStep1Help} action={<Btn testID="meterRate" small kind="outlined" label={rate ? t.mtrChange : t.mtrSet} onPress={setRate} />} />
          <Step n={2} title={t.mtrStep2} sub={t.mtrStep2Help} action={<Btn testID="meterStickers" small kind="outlined" label={t.mtrPrint} onPress={stickers} />} />
          <Step n={3} title={t.mtrStep3} sub={t.mtrStep3Help} />
        </Card>
      )}
      <Row gap={10} style={{ alignItems: 'stretch' }}>{count('todo', t.mtrToRead, C.text)}{count('done', t.mtrRead, C.success, billed)}{count('due', t.mtrNotPaid, lists.due.length ? C.danger : C.text, due)}</Row>
      {flats.length > 6 && <Input testID="meterSearch" placeholder={t.mtrSearch} aria-label={t.mtrSearch} value={q} onChange={setQ} suffix={<View style={{ paddingRight: 14 }}><Ic n="search" size={20} color={C.textMuted} /></View>} />}
      {shown === 'empty' && <T s={16} w={600}>{t.mtrEmpty}</T>}
      {!list.length && <EmptyState icon={words ? 'search_off' : shown === 'todo' ? 'task_alt' : 'bolt'} art={!words && shown === 'todo' ? 'meters' : null} message={words ? t.searchNoMatch(q) : shown === 'todo' ? t.mtrAllDone : t.mtrNoneYet} />}
      {groups.map((g) => (
        <Col key={g} gap={8}>
          {(groups.length > 1 || flats.some((f) => f.properties?.name !== g)) && <T s={13} w={600} c={C.textMuted}>{g}</T>}
          <Card pad={0}>
            {list.filter((f) => f.properties?.name === g).map((f, i) => <View key={f.id}>{i > 0 && <Line />}<MeterRow f={f} view={shown} read={read(f)} open={() => void (shown === 'due' || read(f) ? history(f) : open({ flat: f.id }))} takeMoney={() => takeMoney(f)} /></View>)}
          </Card>
        </Col>
      ))}
      {shown !== 'empty' && lists.empty.length > 0 && <Card pad={0}><Go icon="door_front_door_outlined" label={`${t.mtrEmpty} (${lists.empty.length})`} onPress={() => setTab('empty')} /></Card>}
      {mains.filter((p) => !property || p.id === property).map((p) => <MainMeter key={p.id} p={p} flats={all.filter((f) => f.property_id === p.id)} changed={reload} />)}
      {ready && <Row gap={12} style={{ alignItems: 'stretch' }}><Tool testID="meterRate" icon="currency_rupee" title={t.mtrRateValue(unit(rate))} sub={t.mtrChange} onPress={setRate} /><Tool testID="meterStickers" icon="qr_code_2" title={t.mtrStickersShort} sub={t.mtrPrint} onPress={stickers} /></Row>}
    </Page>
  );
}
/** How far this month's round is. The camera button is the page's main button. */
function Round({ month, done, of }: { month: string; done: number; of: number }) {
  const phone = usePhone();
  return (
    <Card hero pad={phone ? 16 : undefined} gap={10}>
      <Row gap={12}><View style={{ flex: 1 }}><T s={13} c="rgba(255,255,255,0.78)">{month}</T><T s={phone ? 20 : 26} w={600} c="#fff" lh={1.3}>{of > 0 && done === of ? t.mtrRoundDone : t.mtrRound(done, of)}</T></View><Art pic="meters" size={phone ? 64 : 88} /></Row>
      <View role="progressbar" aria-label={t.mtrRound(done, of)} style={{ height: 10, borderRadius: 5, backgroundColor: 'rgba(255,255,255,0.25)' }}><View style={{ height: 10, borderRadius: 5, backgroundColor: '#fff', width: `${of ? (100 * done) / of : 0}%` }} /></View>
    </Card>
  );
}
/** A large number that also picks the list below it. */
export const Count = ({ n, label, color, money, on, onPress, testID }: { n: number | string; label: string; color: string; money: number; on: boolean; onPress: () => void; testID: string }) => (
  <Pressable testID={testID} role="button" aria-selected={on} onPress={onPress} style={({ pressed }) => ({ flex: 1, minWidth: 0, minHeight: 92, paddingVertical: 10, paddingHorizontal: 4, alignItems: 'center', justifyContent: 'center', borderRadius: R.lg, borderWidth: 2, borderColor: on ? C.primary : 'transparent', backgroundColor: on ? C.primarySoft : C.surface, opacity: pressed ? 0.7 : 1 })}>
    <T s={26} w={600} lh={1.15} c={color}>{n}</T><T s={13} w={500} center>{label}</T>{money > 0 && <T s={12} c={C.textMuted} max={1}>{inr(money)}</T>}
  </Pressable>
);
/** The owner's main meter (P3-OPR-06): it counts the tenants' sub-meters too, so main − tenants = what the owner used. */
function MainMeter({ p, flats, changed }: { p: Rec; flats: Rec[]; changed: () => Promise<void> }) {
  const [last, prev] = (p.main_meter_readings ?? []) as Rec[], period = last?.units != null && prev;
  // the tenants' units read after the earlier main reading, up to this one
  const tenants = period ? flats.flatMap((f) => (f.meter_readings ?? []) as Rec[]).filter((r) => r.units != null && r.read_on > prev.read_on && r.read_on <= last.read_on).reduce((n, r) => n + cents(r.units), 0) : 0;
  const main = period ? cents(last.units) : 0, mine = main - tenants, phone = usePhone();
  const add = async () => { if (await openDialog((close) => <MainReading p={p} last={last} close={close} />)) await changed(); };
  const remove = async () => { if ((await ask(t.mainDeleteConfirm, t.mtrDelete)) && (await write(() => api.delete('/main-meter-readings/' + last.id)))) await changed(); };
  const fact = (label: string, value: number, strong?: boolean) => <View style={{ flex: 1, minWidth: 0 }}><T s={12} c={C.textMuted}>{label}</T><T s={phone ? 17 : 20} w={600} c={strong ? C.primaryDark : C.text} max={1}>{phone ? plain(value) : t.mtrUnits(plain(value))}</T></View>;
  return (
    <Card testID={'mainMeter' + p.id} gap={12}>
      <Row gap={12}>
        <IconTile n="bolt" t="warning" />
        <View style={{ flex: 1, minWidth: 0 }}><T s={16} w={600}>{t.mainMeter}</T><T s={13} c={C.textMuted}>{p.name}</T><T s={12} c={C.textMuted}>{last ? t.mtrLastShort(num(last.reading), fmtDate(last.read_on)) : t.mtrNever}</T></View>
        <Btn testID="mainAdd" small kind="outlined" icon="add" label={phone ? t.mainAddShort : t.mainAdd} onPress={add} />
      </Row>
      {period ? (
        <>
          {mine >= 0 && main > 0 && <View aria-hidden style={{ flexDirection: 'row', height: 12, borderRadius: 6, overflow: 'hidden', backgroundColor: C.goldSoft }}><View style={{ width: `${(100 * tenants) / main}%`, backgroundColor: C.gold }} /><View style={{ flex: 1, backgroundColor: C.primary }} /></View>}
          <Row gap={12}>{fact(t.mainTotal, main)}{fact(t.mainTenants, tenants)}{fact(t.mainYou, mine, true)}</Row>
          <T s={12} c={mine < 0 ? C.warning : C.textMuted}>{mine < 0 ? t.mainOdd : t.mainPeriod(fmtDate(prev.read_on), fmtDate(last.read_on))}</T>
        </>
      ) : last && <T s={13} c={C.textSecondary}>{t.mainFirst}</T>}
      {last && <Btn testID="mainDelete" small kind="text" label={t.mtrDelete} onPress={remove} style={{ alignSelf: 'flex-start' }} />}
    </Card>
  );
}
function MainReading({ p, last, close }: { p: Rec; last?: Rec; close: (v?: unknown) => void }) {
  const f = useForm({ reading: '', date: today(), fresh: false }), v = f.v, now = cents(v.reading), before = last ? cents(last.reading) : NaN;
  const save = () => api.post('/main-meter-readings', { propertyId: p.id, reading: amountOf(v.reading), readOn: v.date, newMeter: v.fresh });
  return (
    <FormDialog title={t.mainMeter} width={440} close={close} f={f} save={save} saveLabel={t.mtrSaveReading}>
      <T center c={C.textMuted}>{p.name}</T>
      <Before last={last} />
      <BigNumber f={f} rule={(x) => amount(true)(x) || (!!last && !v.fresh && cents(x) < before && t.mtrTooLow(plain(before)))} auto />
      {last && (v.fresh || now < before) && <Check testID="newMeter" on={v.fresh} label={t.mtrNewMeter} onChange={(fresh) => f.set({ fresh, reading: v.reading })} />}
      <DateField f={f} k="date" label={t.mtrDate} first={last?.read_on} last={today()} />
    </FormDialog>
  );
}
/** Price and stickers: cards on a computer, small buttons on a phone so the list of flats starts higher. */
const Tool = ({ icon, title, sub, onPress, testID }: { icon: string; title: string; sub: string; onPress: () => unknown; testID: string }) => (usePhone() ? <Btn testID={testID} small kind="outlined" icon={icon} label={title} onPress={onPress} style={{ flex: 1, minHeight: 44, borderWidth: 1, borderColor: C.inputBorder }} /> :
  <Card testID={testID} pad={14} onPress={onPress} style={{ flex: 1 }}><Row gap={10}><IconTile n={icon} size={36} /><View style={{ flex: 1, minWidth: 0 }}><T w={600}>{title}</T><T s={13} c={C.link}>{sub}</T></View></Row></Card>
);
const Step = ({ n, ok, title, sub, action }: { n: number; ok?: boolean; title: string; sub: string; action?: ReactNode }) => (
  <Row gap={12} style={{ paddingVertical: 10 }}>
    <View style={{ width: 30, height: 30, borderRadius: 15, alignItems: 'center', justifyContent: 'center', backgroundColor: ok ? C.successSoft : C.primarySoft }}>{ok ? <Ic n="check" size={18} color={C.success} /> : <T s={14} w={600} c={C.primaryDark}>{n}</T>}</View>
    <View style={{ flex: 1, minWidth: 0 }}><T w={600}>{title}</T><T s={13} c={C.textMuted}>{sub}</T></View>{action}
  </Row>
);
/** One meter. Not read: a tap opens the new reading. Read: the old ones. Not paid: take the money, call or remind. */
function MeterRow({ f, view, read, open, takeMoney }: { f: Rec; view: View4; read: boolean; open: () => void; takeMoney: () => unknown }) {
  const phone = usePhone(), o = f.lease?.occupants, last = f.last as Rec | null, due = view === 'due', bill = due ? f.due : last?.amount;
  return (
    <View>
      <Pressable testID={'meter' + f.id} role="button" onPress={open} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 72, paddingHorizontal: 14, paddingVertical: 12, opacity: pressed ? 0.7 : 1 })}>
        <IconTile n={read ? 'check' : 'bolt'} t={read ? 'success' : 'primary'} />
        <View style={{ flex: 1, minWidth: 0 }}>
          <T s={16} w={600}>{flatLabel(f)}</T>{!!o?.name && <T s={13} c={C.textSecondary} max={1}>{o.name}</T>}
          <T s={12} c={C.textMuted}>{last ? (read && last.units != null ? `${num(last.reading)} · ${t.mtrUnits(num(last.units))}` : t.mtrLastShort(num(last.reading), fmtDate(last.read_on))) : t.mtrNever}</T>
        </View>
        {due || read ? bill != null && <Col gap={2} style={{ alignItems: 'flex-end' }}><T s={due ? 18 : undefined} w={600} c={due ? C.danger : undefined}>{inr(bill)}</T>{!due && last?.invoices && <Status s={last.invoices.status} tone={invoiceTone} />}</Col>
          : <View style={{ minHeight: 44, paddingHorizontal: 16, borderRadius: 999, justifyContent: 'center', backgroundColor: C.primarySoft }}><T s={14} w={600} c={C.primaryDark}>{t.mtrReadNow}</T></View>}
      </Pressable>
      {due && <Row gap={8} style={{ paddingLeft: 14, paddingRight: 8, paddingBottom: 12 }}><Btn testID={'takeMoney' + f.id} icon="payments_outlined" label={t.ckTakeMoney} onPress={takeMoney} style={phone && { flex: 1 }} /><ContactButtons phone={o?.phone} name={o?.name ?? ''} message={(m) => m.mtrRemind(o?.name ?? '', flatLabel(f), inr(f.due))} /></Row>}
    </View>
  );
}

type Found = { key: string | null; reading: number | null; note: string };
/** Photo → flat and number (the owner checks both) → units → amount → the bill. Without a photo everything is typed. */
function Reading({ photo: first, flat, flats, rate, close }: { photo?: Picked; flat?: string; flats: Rec[]; rate: number | null; close: (v?: Rec | 'old') => void }) {
  const f = useForm({ flat: flat ?? null as string | null, reading: '', rate: rate ? String(rate) : '', date: today(), due: addDays(today(), 7), bill: true, fresh: false });
  const [photo, setPhoto] = useState(first), [busy, setBusy] = useState(!!first), [got, setGot] = useState<Found | null>(null), [more, setMore] = useState(false), [pick, setPick] = useState(!flat);
  useEffect(() => {
    if (!photo) return;
    let here = true;
    setBusy(true); setGot(null);
    void (async () => {
      let key: string | null = null, note: string = t.mtrCheck, reading: number | null = null, found: string | null = null;
      try {
        const [k, qr] = await Promise.all([upload('meters', photo), readQr(photo).catch(() => null)]);
        key = k;
        const a = await api.post('/meter-readings/scan', { fileKey: k, qr });
        reading = a.reading; found = a.flatId;
        note = ({ NOT_READ: t.mtrNotRead, NOT_KWH: t.mtrNotKwh, NOT_SURE: t.mtrNotSure } as Rec)[a.problem] ?? t.mtrCheck;
      } catch (e) { note = `${errorText(e)} ${t.mtrNotRead}`; } // the owner can still type it
      if (!here) return;
      // a sticker that was read beats the flat the camera was opened from: it is the meter in the photo
      const id = flats.some((x) => x.id === found) ? found : null;
      f.set({ flat: id ?? f.v.flat ?? null, ...(reading !== null ? { reading: String(reading) } : {}) });
      setPick(!id && !f.v.flat); setGot({ key, reading, note: id || f.v.flat ? note : `${note} ${t.mtrNoSticker}` }); setBusy(false);
    })();
    return () => { here = false; };
  }, [photo]); // eslint-disable-line react-hooks/exhaustive-deps
  const take = async (camera: boolean) => { const p = await pickPhoto(camera); if (p) setPhoto(p); };
  const phone = usePhone(), v = f.v, chosen = flats.find((x) => x.id === v.flat), last = chosen?.last as Rec | null | undefined, lease = chosen?.lease as Rec | null | undefined, name = lease?.occupants?.name ?? '';
  const now = cents(v.reading), before = last ? cents(last.reading) : NaN, counted = !!last && !v.fresh, used = counted ? now - before : NaN, price = cents(v.rate);
  const billable = !!lease && used > 0, total = billable && v.bill && price > 0 ? Math.round((used * price) / 100) : 0; // hundredths of a rupee, like the server
  const usual = usualUnits(chosen), high = counted && usual > 0 && used / 100 > usual * 2;
  const save = async () => {
    const r = await api.post('/meter-readings', { flatId: v.flat, reading: amountOf(v.reading), readOn: v.date, rate: amountOf(v.rate) || null, dueDate: v.due, bill: v.bill, newMeter: v.fresh, photoKey: got?.key ?? null, aiReading: got?.reading ?? null });
    return { ...r, flat: chosen, name, phone: lease?.occupants?.phone, before: plain(before), now: plain(now), rate: v.rate, due: v.due };
  };
  const readingRule = (x: string) => amount(true)(x) || (counted && cents(x) < before && t.mtrTooLow(plain(before)));
  return (
    <FormDialog title={t.mtrNewReading} width={480} close={close} f={f} save={save} off={busy} saveLabel={total > 0 ? t.mtrSaveBill(inr(total / 100, true)) : t.mtrSaveReading}>
      {chosen && !pick ? (
        <Row gap={12}><IconTile n="bolt" size={44} /><View style={{ flex: 1, minWidth: 0 }}><T s={18} w={600}>{flatLabel(chosen)}</T><T s={13} c={C.textMuted} max={1}>{[name || t.mtrEmptyFlat, chosen.properties?.name].filter(Boolean).join(' · ')}</T></View><Btn testID="changeFlat" small kind="text" label={t.mtrChange} onPress={() => setPick(true)} /></Row>
      ) : <FlatField f={f} flats={flats} onChange={() => { f.set({ fresh: false }); setPick(false); }} />}
      {photo?.uri && <Image source={{ uri: photo.uri }} resizeMode="contain" aria-label={t.mtrSeePhoto} style={{ width: '100%', height: 190, borderRadius: R.md, backgroundColor: C.surfaceAlt }} />}
      {busy ? <T center c={C.textMuted}>{t.mtrReading}</T> : got && <Note icon="info_outline" t={got.reading === null || got.note !== t.mtrCheck ? 'warning' : 'primary'}>{got.note}</Note>}
      {photo ? !busy && <Btn testID="readingPhoto" small kind="text" icon="photo_camera" label={t.mtrRetake} onPress={() => take(true)} style={{ alignSelf: 'center' }} /> : chosen && !pick && (
        <Col gap={8}>
          <Row gap={10}><Btn testID="readingPhoto" kind="outlined" icon="photo_camera" label={t.mtrPhoto} onPress={() => take(true)} style={{ flex: 1, minHeight: 52, borderColor: C.primary }} />{phone && <IconBtn n="photo_library" color={C.primary} label={t.mtrGallery} onPress={() => take(false)} />}</Row>
          <T center s={13} c={C.textMuted}>{t.mtrOr}</T>
        </Col>
      )}
      {chosen && <Before last={last} />}
      <BigNumber f={f} rule={readingRule} auto={!photo && !!chosen} />
      {last && (v.fresh || now < before) && <Check testID="newMeter" on={v.fresh} label={t.mtrNewMeter} sub={t.mtrNewMeterHelp} onChange={(fresh) => f.set({ fresh, reading: v.reading })} />}
      {high && <Note icon="warning" t="warning">{t.mtrHigh(plain(used), Math.round(usual))}</Note>}
      {chosen && now >= 0 && !(used < 0) && (
        <Col testID="meterSum" gap={2} style={{ padding: 16, borderRadius: R.lg, backgroundColor: C.primarySoft, alignItems: 'center' }}>
          {total > 0 ? <><T s={30} w={600} c={C.primaryDark} lh={1.2}>{inr(total / 100, true)}</T><T c={C.textSecondary}>{`${t.mtrUnits(plain(used))} × ${unit(price / 100)}`}</T></>
            : <T center>{!counted ? (v.fresh ? t.mtrNewMeterHelp : t.mtrFirst) : !lease ? t.mtrVacant : used === 0 ? t.mtrZero : t.mtrUnits(plain(used))}</T>}
          {billable && last!.read_on < lease!.start_date && <T s={13} center c={C.warning}>{t.mtrBefore(fmtDate(last!.read_on), name)}</T>}
        </Col>
      )}
      {billable && v.bill && (more || !rate) && <Field f={f} k="rate" label={t.mtrRate} prefix="₹" inputMode="decimal" rule={(x) => !(cents(x) > 0) && t.mtrRateRequired} />}
      {more && <><FieldRow><DateField f={f} k="date" label={t.mtrDate} first={last?.read_on} last={today()} />{billable && v.bill && <DateField f={f} k="due" label={t.dueDate} first={today()} />}</FieldRow>{billable && <Check testID="makeBill" on={v.bill} label={t.mtrMakeBill(name)} onChange={(bill) => f.set({ bill })} />}</>}
      {chosen && !more && <Btn testID="moreOptions" kind="text" icon="tune" label={billable && v.bill ? t.mtrOptionsDue(fmtDate(v.due)) : t.mtrOptions} onPress={() => setMore(true)} />}
      {last && v.flat === flat && !photo && <Btn testID="oldReadings" kind="text" icon="receipt_long_outlined" label={t.mtrHistory} onPress={() => close('old')} />}
    </FormDialog>
  );
}
/** The last number, right above the box for the new one: the digits are easy to compare. */
const Before = ({ last }: { last?: Rec | null }) => (last ? (
  <Row gap={12} style={{ paddingVertical: 12, paddingHorizontal: 16, borderRadius: R.lg, backgroundColor: C.surfaceAlt }}>
    <View style={{ flex: 1, minWidth: 0 }}><T s={13} w={500} c={C.textLabel}>{t.mtrLastNumber}</T><T s={12} c={C.textMuted}>{fmtDate(last.read_on)}</T></View><T s={26} w={600} ls={2} c={C.textSecondary}>{num(last.reading)}</T>
  </Row>
) : <T center s={13} c={C.textMuted}>{t.mtrNever}</T>);
/** The one number that matters, large enough to compare with the photo. */
export function BigNumber({ f, rule, auto }: { f: FormState<any>; rule: (v: string) => string | false; auto: boolean }) {
  const [focus, setFocus] = useState(false), error = f.err.reading;
  return (
    <Bind f={f} k="reading" rule={rule}>
      <T center s={13} w={500} c={error ? C.danger : C.textLabel}>{t.mtrNow}</T>
      <TextInput testID="reading" aria-label={t.mtrNow} aria-invalid={!!error} value={f.v.reading} onChangeText={(reading) => f.set({ reading })} inputMode="decimal" autoFocus={auto} placeholder="0" placeholderTextColor={C.hatch} onFocus={() => setFocus(true)} onBlur={() => setFocus(false)}
        style={[{ marginTop: 6, width: '100%', minHeight: 72, textAlign: 'center', fontFamily: FONT[600], fontSize: 34, letterSpacing: 2, color: C.text, backgroundColor: C.surface, borderWidth: 2, borderColor: error ? C.danger : focus ? C.primary : C.inputBorder, borderRadius: R.lg }, { outlineStyle: 'none' } as any]} />
      {error && <T center s={13} c={C.danger} style={{ marginTop: 6 }}>{error}</T>}
    </Bind>
  );
}
/** After saving: tell the tenant, or go straight to the next meter. */
function Saved({ m, left, next, close, go }: { m: Rec; left: number; next?: Rec; close: () => void; go: () => unknown }) {
  const billed = !!m.invoiceId, text = counts.texts(m.phone).mtrMessage(m.name, flatLabel(m.flat), m.before, m.now, num(m.units), unit(m.rate), inr(m.amount, true), fmtDate(m.due));
  return (
    <Dialog small title={billed ? t.mtrBilled(inr(m.amount, true)) : t.mtrSaved} icon={<Ic n="check_circle" size={48} color={C.success} />} close={close} actions={[
      { label: t.close, kind: 'text', onPress: close }, ...(billed && m.phone ? [{ label: t.shareWhatsapp, icon: 'chat_outlined', kind: 'outlined' as const, onPress: () => openUrl(`https://wa.me/${m.phone.replace('+', '')}?text=${encodeURIComponent(text)}`) }] : []),
      ...(next ? [{ testID: 'nextMeter', label: t.mtrNext, icon: 'arrow_forward', onPress: go }] : []),
    ]}><Col gap={8}><T c={C.textSecondary}>{[flatLabel(m.flat), billed && m.name, m.units != null && t.mtrUnits(num(m.units))].filter(Boolean).join(' · ')}</T><T w={500} c={next ? undefined : C.success}>{next ? t.mtrLeft(left, flatLabel(next)) : t.mtrAllDone}</T></Col></Dialog>
  );
}
/** The last six billed readings, oldest first, for the bars. */
const used = (list: Rec[]) => list.filter((r) => r.units != null).slice(0, 6).reverse();
function History({ f, close, changed }: { f: Rec; close: (v?: string) => void; changed: () => Promise<void> }) {
  const q = useLoad(() => rows(db.from('meter_readings').select('id,read_on,reading,units,rate,amount,photo_key,invoices(id,invoice_no,status)').eq('flat_id', f.id).is('deleted_at', null).order('created_at', { ascending: false }).limit(60)), 'meterHistory:' + f.id);
  const remove = async (id: string) => { if ((await ask(t.mtrDeleteConfirm, t.mtrDelete)) && (await write(() => api.delete('/meter-readings/' + id)))) { await q.reload(); await changed(); } };
  return (
    <Dialog title={`${t.mtrHistory} · ${flatLabel(f)}`} width={560} close={() => close()} actions={[{ label: t.close, kind: 'text', onPress: () => close() }, { label: t.mtrStickers, icon: 'qr_code_2', kind: 'text', onPress: () => openPdf(`/meters/stickers?propertyId=${f.property_id}&flatId=${f.id}`, 'meter-sticker') }, { testID: 'typeReading', label: t.mtrNewReading, icon: 'edit', onPress: () => close('type') }]}>
      <Load of={q}>
        {(list) => !list.length ? <T c={C.textMuted}>{t.mtrNever}</T> : (
          <>{used(list).length > 1 && <View style={{ marginBottom: 14 }}><T s={13} c={C.textMuted}>{t.mtrUsed}</T><MonthBars height={190} labels={used(list).map((r) => monthName(r.read_on))} values={used(list).map((r) => num(r.units))} format={(x) => t.mtrUnits(x)} bubble={String} /></View>}
          {list.map((r, i) => (
            <Row key={r.id} gap={8} style={{ paddingVertical: 10, borderTopWidth: i ? 1 : 0, borderColor: C.divider }}>
              <View style={{ flex: 1, minWidth: 0 }}><T w={600}>{num(r.reading)}</T><T s={13} c={C.textMuted}>{[fmtDate(r.read_on), r.units != null && t.mtrUnits(num(r.units)), r.rate != null && t.mtrRateValue(unit(r.rate))].filter(Boolean).join(' · ')}</T></View>
              {r.amount != null && <Col gap={2} style={{ alignItems: 'flex-end' }}><T w={600}>{inr(r.amount, true)}</T>{r.invoices && <Status s={r.invoices.status} tone={invoiceTone} />}</Col>}
              {r.photo_key && <IconBtn n="image" label={t.mtrSeePhoto} onPress={() => openStored(r.photo_key)} />}{i === 0 && <IconBtn testID="deleteReading" n="delete_outline" color={C.danger} label={t.mtrDelete} onPress={() => remove(r.id)} />}
            </Row>
          ))}</>
        )}
      </Load>
    </Dialog>
  );
}
function Rate({ rate, close }: { rate: number | null; close: (v?: any) => void }) {
  const f = useForm({ rate: rate ? String(rate) : '' });
  return <FormDialog title={t.mtrRate} close={close} f={f} save={async () => { await api.put('/settings/electricity-rate', { rate: amountOf(f.v.rate) }); return true; }}><Field f={f} k="rate" label={t.mtrRate} prefix="₹" inputMode="decimal" help={t.mtrRateHelp} rule={(x) => !(cents(x) > 0) && t.mtrRateRequired} /></FormDialog>;
}
/** One A4 PDF per property. */
function stickersDialog(flats: Rec[], picked: string | null) {
  const list = [...new Map(flats.map((f) => [f.property_id as string, f.properties?.name as string]))].map(([value, label]) => ({ value, label }));
  return void openDialog((close) => <Stickers list={list} picked={picked ?? list[0].value} close={() => close()} />);
}
function Stickers({ list, picked, close }: { list: { value: string; label: string }[]; picked: string; close: () => void }) {
  const [id, setId] = useState(list.some((p) => p.value === picked) ? picked : list[0].value);
  return (
    <Dialog title={t.mtrStickers} close={close} actions={[{ label: t.close, kind: 'text', onPress: close }, { testID: 'printStickers', label: t.downloadPdf, icon: 'download_outlined', onPress: () => openPdf('/meters/stickers?propertyId=' + id, 'meter-stickers') }]}>
      <Col gap={16}><T>{t.mtrStickersHelp}</T>{list.length > 1 && <Select label={t.property} value={id} options={list} onChange={setId} />}</Col>
    </Dialog>
  );
}
