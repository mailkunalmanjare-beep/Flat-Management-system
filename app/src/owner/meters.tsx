// Light bills (P3-OPR-06, ADR-049): photograph a flat's electricity meter with its sticker; units × price becomes the tenant's bill.
import React, { useEffect, useState } from 'react';
import { Image, Pressable, View } from 'react-native';
import { addDays, fmtDate, inr, isoMonth, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { errorText } from '../core/errors';
import { api, db, row, rows } from '../core/session';
import { use } from '../core/store';
import { openUrl, pickPhoto, readQr, type Picked } from '../device';
import { Btn, Card, Col, EmptyState, IconBtn, IconTile, Line, Note, Row, T } from '../ui/base';
import { PillTabs } from '../ui/data';
import { Check, DateField, Field, FormDialog, Select, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { Dialog, openDialog } from '../ui/overlay';
import { C, R, usePhone } from '../ui/theme';
import { amount, amountOf, ask, FieldRow, FlatField, flatLabel, flatWhere, Frame, invoiceTone, Load, openPdf, openStored, Page, refreshCounts, selectedProperty, Status, t, upload, write } from './ui';

/** Hundredths, so units and money stay exact; NaN while the text is no number. */
const cents = (v: unknown) => (String(v ?? '').trim() === '' ? NaN : Math.round(Number(amountOf(String(v))) * 100));
const plain = (hundredths: number) => String(hundredths / 100);
const unit = (rate: unknown) => inr(rate, true).replace(/\.00$/, '');

async function load() {
  const [flats, leases, settings] = await Promise.all([
    // the newest reading of each flat
    rows(db.from('flats').select('id,number,status,property_id,blocks(name),properties(name),meter_readings(id,reading,units,amount,read_on)').is('deleted_at', null).order('number')
      .is('meter_readings.deleted_at', null).order('created_at', { referencedTable: 'meter_readings', ascending: false }).limit(1, { referencedTable: 'meter_readings' })),
    rows(db.from('leases').select('flat_id,start_date,occupants(name,phone)').eq('status', 'ACTIVE').is('deleted_at', null)), row(db.from('org_settings').select('electricity_rate').single()),
  ]);
  const lease = new Map(leases.map((l) => [l.flat_id, l]));
  return { rate: settings?.electricity_rate as number | null, flats: flats.map((f): Rec => ({ ...f, last: f.meter_readings?.[0] ?? null, lease: lease.get(f.id) ?? null })) };
}
export function MetersScreen() {
  const q = useLoad(load, 'meters', { keep: true });
  return <Frame title={t.navMeters}><Load of={q}>{(d, reload) => <Meters {...d} reload={reload} />}</Load></Frame>;
}
function Meters({ flats: all, rate, reload }: { flats: Rec[]; rate: number | null; reload: () => Promise<void> }) {
  const phone = usePhone(), property = use(selectedProperty).id, flats = all.filter((f) => !property || f.property_id === property), [tab, setTab] = useState(0);
  const month = isoMonth(new Date()), done = flats.filter((f) => f.last?.read_on.startsWith(month)), todo = flats.filter((f) => !done.includes(f)), list = tab ? done : todo;
  const read = async (x: { photo?: Picked; flat?: string }) => {
    const saved = await openDialog<Rec>((close) => <Reading {...x} flats={all} rate={rate} close={close} />);
    if (!saved) return;
    refreshCounts(); await reload();
    await openDialog((close) => <Saved m={saved} close={() => close()} next={() => { close(); return photo(true); }} />);
  };
  /** The chooser must open inside the tap itself, or the browser blocks it. */
  const photo = async (camera: boolean, flat?: string) => { const p = await pickPhoto(camera); if (p) void read({ photo: p, flat }); };
  const history = async (f: Rec) => { const next = await openDialog<string>((close) => <History f={f} close={close} changed={reload} />); if (next === 'type') await read({ flat: f.id }); };
  const setRate = async () => { if (await openDialog((close) => <Rate rate={rate} close={close} />)) await reload(); };
  if (!all.length) return <Page><EmptyState icon="bolt" message={t.mtrNoFlats} /></Page>;
  return (
    <Page>
      <Card gap={14}>
        <Row gap={14} top><IconTile n="bolt" size={44} t="primary" /><View style={{ flex: 1 }}><T c={C.textSecondary}>{t.mtrHelp}</T></View></Row>
        <Row wrap gap={10}>
          <Btn testID="meterPhoto" icon="photo_camera" label={t.mtrPhoto} onPress={() => photo(true)} style={phone ? { width: '100%' } : undefined} />
          {phone && <Btn kind="outlined" icon="photo_library" label={t.mtrGallery} onPress={() => photo(false)} />}<Btn testID="meterType" kind="outlined" icon="edit" label={t.mtrType} onPress={() => void read({})} />
        </Row>
        <Line />
        <Row wrap gap={8}>
          <View style={{ flex: 1, minWidth: 150 }}><T s={13} c={C.textMuted}>{t.mtrRate}</T><T w={600}>{rate ? t.mtrRateValue(unit(rate)) : t.mtrRateNone}</T></View>
          <Btn testID="meterRate" kind="text" icon="edit" label={t.edit} onPress={setRate} /><Btn testID="meterStickers" kind="text" icon="qr_code_2" label={t.mtrStickers} onPress={() => stickersDialog(all, property)} />
        </Row>
      </Card>
      <PillTabs labels={[t.mtrToRead, t.mtrDone]} counts={[todo.length, done.length]} selected={tab} onSelect={setTab} />
      {!list.length ? <EmptyState icon={tab ? 'bolt' : 'task_alt'} message={tab ? t.mtrNever : t.mtrAllDone} /> : (
        <Card pad={0}>
          {list.map((f, i) => (
            <View key={f.id}>
              {i > 0 && <Line />}
              <Row style={{ paddingLeft: 16, paddingRight: 6 }}>
                <Pressable testID={'meter' + f.id} role="button" onPress={() => void history(f)} style={({ pressed }) => ({ flex: 1, minWidth: 0, paddingVertical: 12, opacity: pressed ? 0.7 : 1 })}>
                  <T w={600}>{[flatWhere(f), f.lease?.occupants?.name].filter(Boolean).join(' · ')}</T>
                  <T s={13} c={C.textMuted}>{f.last ? t.mtrLast(num(f.last.reading), fmtDate(f.last.read_on)) : t.mtrNever}</T>
                  {f.last?.units != null && <T s={13}>{[t.mtrUnits(num(f.last.units)), f.last.amount != null && inr(f.last.amount, true)].filter(Boolean).join(' · ')}</T>}
                </Pressable>
                <IconBtn testID={'meterPhoto' + f.id} n="photo_camera" color={C.primary} label={`${t.mtrPhoto} ${flatLabel(f)}`} onPress={() => photo(true, f.id)} />
              </Row>
            </View>
          ))}
        </Card>
      )}
    </Page>
  );
}

type Found = { key: string | null; reading: number | null; note: string };
/** Photo → flat and number (the owner checks both) → units → amount → the bill. Without a photo everything is typed. */
function Reading({ photo, flat, flats, rate, close }: { photo?: Picked; flat?: string; flats: Rec[]; rate: number | null; close: (v?: Rec) => void }) {
  const f = useForm({ flat: flat ?? null as string | null, reading: '', rate: rate ? String(rate) : '', date: today(), due: addDays(today(), 7), bill: true, fresh: false });
  const [busy, setBusy] = useState(!!photo), [got, setGot] = useState<Found | null>(null);
  useEffect(() => {
    if (!photo) return;
    let here = true;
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
      f.set({ flat: id ?? flat ?? null, ...(reading !== null ? { reading: String(reading) } : {}) });
      setGot({ key, reading, note: id || flat ? note : `${note} ${t.mtrNoSticker}` }); setBusy(false);
    })();
    return () => { here = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps
  const v = f.v, chosen = flats.find((x) => x.id === v.flat), last = chosen?.last as Rec | null | undefined, lease = chosen?.lease as Rec | null | undefined, name = lease?.occupants?.name ?? '';
  const now = cents(v.reading), before = last ? cents(last.reading) : NaN, counted = !!last && !v.fresh, used = counted ? now - before : NaN, price = cents(v.rate);
  const billable = !!lease && used > 0, total = billable && v.bill && price > 0 ? Math.round((used * price) / 100) : 0; // hundredths of a rupee, like the server
  const save = async () => {
    const r = await api.post('/meter-readings', { flatId: v.flat, reading: amountOf(v.reading), readOn: v.date, rate: amountOf(v.rate) || null, dueDate: v.due, bill: v.bill, newMeter: v.fresh, photoKey: got?.key ?? null, aiReading: got?.reading ?? null });
    return { ...r, flat: chosen, name, phone: lease?.occupants?.phone, before: plain(before), now: plain(now), rate: v.rate, due: v.due };
  };
  const fact = (k: string, x: string, big = false) => <Row gap={8}><View style={{ flex: 1 }}><T c={C.textSecondary}>{k}</T></View><T w={600} s={big ? 20 : 14}>{x}</T></Row>;
  return (
    <FormDialog title={t.mtrNewReading} width={520} close={close} f={f} save={save} off={busy}>
      {photo?.uri && <Image source={{ uri: photo.uri }} resizeMode="contain" aria-label={t.mtrSeePhoto} style={{ width: '100%', height: 220, borderRadius: R.md, backgroundColor: C.surfaceAlt }} />}
      {busy ? <T center c={C.textMuted}>{t.mtrReading}</T> : got && <Note icon="info_outline" t={got.reading === null || got.note !== t.mtrCheck ? 'warning' : 'primary'}>{got.note}</Note>}
      <FlatField f={f} flats={flats} onChange={() => f.set({ fresh: false })} />
      {chosen && <T c={C.textSecondary}>{last ? t.mtrLast(num(last.reading), fmtDate(last.read_on)) : t.mtrNever}</T>}
      <Field f={f} k="reading" label={t.mtrNow} inputMode="decimal" rule={(x) => amount(true)(x) || (counted && cents(x) < before && t.mtrTooLow(plain(before)))} />
      {last && (v.fresh || now < before) && <Check testID="newMeter" on={v.fresh} label={t.mtrNewMeter} sub={t.mtrNewMeterHelp} onChange={(fresh) => f.set({ fresh, reading: v.reading })} />}
      {billable && v.bill && <Field f={f} k="rate" label={t.mtrRate} prefix="₹" inputMode="decimal" rule={(x) => !(cents(x) > 0) && t.mtrRateRequired} />}
      <FieldRow><DateField f={f} k="date" label={t.mtrDate} first={last?.read_on} last={today()} />{billable && v.bill && <DateField f={f} k="due" label={t.dueDate} first={today()} />}</FieldRow>
      {chosen && now >= 0 && !(used < 0) && (
        <Col testID="meterSum" gap={8} style={{ padding: 14, borderRadius: R.md, backgroundColor: C.primarySoft }}>
          {counted && <>{fact(t.mtrPrevious, plain(before))}{fact(t.mtrNow, plain(now))}{fact(t.mtrUsed, plain(used))}</>}
          {total > 0 && <><Line />{fact(`${t.mtrAmount} (${plain(used)} × ${unit(price / 100)})`, inr(total / 100, true), true)}</>}
          {!counted ? <T>{v.fresh ? t.mtrNewMeterHelp : t.mtrFirst}</T> : !lease ? <T>{t.mtrVacant}</T> : used === 0 && <T>{t.mtrZero}</T>}
          {billable && last!.read_on < lease!.start_date && <T s={13} c={C.warning}>{t.mtrBefore(fmtDate(last!.read_on), name)}</T>}
        </Col>
      )}
      {billable && <Check testID="makeBill" on={v.bill} label={t.mtrMakeBill(name)} onChange={(bill) => f.set({ bill })} />}
    </FormDialog>
  );
}
/** After saving: tell the tenant, or go straight to the next meter. */
function Saved({ m, close, next }: { m: Rec; close: () => void; next: () => unknown }) {
  const billed = !!m.invoiceId, text = t.mtrMessage(m.name, flatLabel(m.flat), m.before, m.now, num(m.units), unit(m.rate), inr(m.amount, true), fmtDate(m.due));
  return (
    <Dialog small title={billed ? t.mtrBilled(inr(m.amount, true)) : t.mtrSaved} icon={<Ic n="check_circle" size={40} color={C.success} />} close={close} actions={[
      { label: t.close, kind: 'text', onPress: close }, ...(billed && m.phone ? [{ label: t.shareWhatsapp, icon: 'chat_outlined', kind: 'outlined' as const, onPress: () => openUrl(`https://wa.me/${m.phone.replace('+', '')}?text=${encodeURIComponent(text)}`) }] : []),
      { testID: 'nextMeter', label: t.mtrNext, icon: 'photo_camera', onPress: next },
    ]}><T c={C.textSecondary}>{[flatWhere(m.flat), billed && m.name, m.units != null && t.mtrUnits(num(m.units))].filter(Boolean).join(' · ')}</T></Dialog>
  );
}
function History({ f, close, changed }: { f: Rec; close: (v?: string) => void; changed: () => Promise<void> }) {
  const q = useLoad(() => rows(db.from('meter_readings').select('id,read_on,reading,units,rate,amount,photo_key,invoices(id,invoice_no,status)').eq('flat_id', f.id).is('deleted_at', null).order('created_at', { ascending: false }).limit(60)), 'meterHistory:' + f.id);
  const remove = async (id: string) => { if ((await ask(t.mtrDeleteConfirm, t.mtrDelete)) && (await write(() => api.delete('/meter-readings/' + id)))) { await q.reload(); await changed(); } };
  return (
    <Dialog title={`${t.mtrHistory} · ${flatLabel(f)}`} width={560} close={() => close()} actions={[{ label: t.close, kind: 'text', onPress: () => close() }, { label: t.mtrStickers, icon: 'qr_code_2', kind: 'text', onPress: () => openPdf(`/meters/stickers?propertyId=${f.property_id}&flatId=${f.id}`, 'meter-sticker') }, { testID: 'typeReading', label: t.mtrNewReading, icon: 'edit', onPress: () => close('type') }]}>
      <Load of={q}>
        {(list) => !list.length ? <T c={C.textMuted}>{t.mtrNever}</T> : (
          <>{list.map((r, i) => (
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
