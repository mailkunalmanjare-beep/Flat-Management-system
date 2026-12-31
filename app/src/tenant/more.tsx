// Port of resident_app/lib/screens/more_screen.dart: account, family, lease and documents.
import { setStringAsync } from 'expo-clipboard';
import React, { useState } from 'react';
import { View } from 'react-native';
import { LANGUAGES } from '../core/lang';
import { addDays, daysBetween, fmtDate, indianMobile, inr, num, ordinal, phoneLabel, toDate, today } from '../core/format';
import { openUrl } from '../device';
import { Btn, Card, Chip, Col, EmptyState, H2, IconBtn, Initials, Line, Row, SectionTitle, T, Tile } from '../ui/base';
import { call } from '../ui/call';
import { Field, FormDialog, pickDate, Select, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { Loaded, useLoad } from '../ui/loaded';
import { confirm, Dialog, openDialog, toast } from '../ui/overlay';
import { RoomGrid, type Shot } from '../ui/room';
import { Page, Split, usePanel } from '../ui/shell';
import { C, usePhone } from '../ui/theme';
import { depositOf } from './dash';
import { Bar } from './home';
import { db, row, rows, type Rec, type TenantSession } from './session';
import { docTone, Frame, lang, LoadedPage, Narrow, openStored, pickAndUpload, StatusTile, storedLink, useOwner, useT, useTenant, type Lang } from './ui';

export function MoreScreen() {
  const { s, t, nav } = useTenant(), phone = usePhone(), me = s.me, o = useOwner();
  const link = (icon: string, title: string, path: string, dot = false) => (
    <Tile key={path} pad={4} title={title} onPress={() => nav.push(path)} trail={<Ic n="chevron_right" color={C.textMuted} />}
      lead={<View><Ic n={icon} color={C.textSecondary} size={22} />{dot && <View style={{ position: 'absolute', right: -2, top: -2, width: 8, height: 8, borderRadius: 4, backgroundColor: C.danger }} />}</View>} />
  );
  return (
    <Frame title={t.navMore}>
      <Narrow>
        <Card pad={14}><Tile lead={<Initials name={me?.name ?? '?'} size={42} />} title={me?.name ?? ''} sub={[me?.email, me?.phone].filter(Boolean).join(phone ? '\n' : ' · ')} /></Card>
        <SectionTitle>{t.myFlats}</SectionTitle>
        {s.flats.map((f) => <Card key={f.flat_id} pad={12}><Tile icon="apartment" title={s.flatLabel(f)} sub={f.relation === 'PRIMARY' ? t.primaryTenant : t.familyMember} onPress={() => s.selectFlat(f.flat_id)} trail={f.flat_id === s.flatId && <Ic n="check_circle" color={C.primary} />} /></Card>)}
        {/* the menu's "Your owner" card is not there on phones */}
        {phone && o && <><SectionTitle>{t.yourOwner}</SectionTitle><Card pad={12}><Tile icon="person_outline" title={o.name ?? o.organization ?? t.owner} sub={[o.name && o.organization, o.phone && phoneLabel(o.phone)].filter(Boolean).join(' · ')} trail={o.phone && <Ic n="call_outlined" color={C.primary} />} onPress={o.phone ? () => call(o.phone, o.name ?? t.owner, t) : undefined} /></Card></>}
        <Card pad={12}>
          {link('verified_user_outlined', t.myProfile, '/more/profile')}{link('description_outlined', t.lease, '/more/lease')}{link('family_restroom', t.family, '/more/family')}{link('folder_outlined', t.documents, '/more/documents')}
          {s.isPrimary && link('local_police_outlined', t.policeVerification, '/more/police')}{s.isPrimary && link('description_outlined', t.rentAgreement, '/more/agreement', s.agreementDue)}
          <Tile pad={4} icon="translate" title={t.language} trail={<View style={{ width: 130 }}><Select<Lang> testID="language" hint={t.language} value={lang.code} onChange={(v) => lang.set(v)} options={LANGUAGES} /></View>} />
        </Card>
        <Card pad={12}>
          <Tile pad={4} testID="signOut" icon="logout" title={t.signOut} onPress={s.signOut} />
          <Tile pad={4} testID="deleteAccount" lead={<Ic n="delete_outline" color={C.danger} size={22} />} title={<T w={500} c={C.danger}>{t.deleteAccount}</T>}
            onPress={async () => { if (await confirm({ title: t.deleteAccount, body: t.deleteConfirm, ok: t.delete, cancel: t.cancel, danger: true })) { await s.api.post('/resident/delete-account', {}); await s.signOut(); } }} />
        </Card>
      </Narrow>
    </Frame>
  );
}

/** P2-RES-04 / ADR-033: the main tenant adds family members, who sign in with their mobile and a password (ADR-050). */
export function FamilyScreen() {
  const { s, t } = useTenant();
  const q = useLoad(() => rows(db.from('resident_invites').select('id, name, family_relation, phone, accepted_at, revoked_at').eq('flat_id', s.flatId!).is('revoked_at', null).order('created_at')), 'family:' + s.flatId);
  const add = async () => {
    const m = await openDialog<Rec>((close) => <AddFamily s={s} close={close} />);
    if (!m) return;
    void q.reload().catch(() => {});
    await openDialog((close) => <SignInDetails m={m} close={() => close()} />);
  };
  return (
    <Frame title={t.family} fab={s.isPrimary && <Btn testID="addFamily" icon="person_add_alt" label={t.addFamily} onPress={add} />}>
      <Loaded of={q} retry={t.retry}>
        {(list, reload) => (
          <Narrow>
            {!s.isPrimary && <T c={C.textMuted}>{t.familyOnlyPrimary}</T>}{!list.length && <EmptyState icon="family_restroom" message={t.familyEmpty} />}
            {list.map((f) => <StatusTile key={f.id} icon="person_outline" title={f.name + (f.family_relation ? ` · ${f.family_relation}` : '')} sub={f.phone} status={<Chip label={f.accepted_at ? t.joined : t.invitePending} t={f.accepted_at ? 'success' : 'warning'} />}
              action={s.isPrimary && <IconBtn n="close" label={t.remove} onPress={async () => { await s.api.delete('/resident/family/' + f.id); await reload(); }} />} />)}
            <View style={{ height: 60 }} />
          </Narrow>
        )}
      </Loaded>
    </Frame>
  );
}
function AddFamily({ s, close }: { s: TenantSession; close: (m?: Rec) => void }) {
  const t = useT(), f = useForm({ name: '', relation: '', phone: '' });
  const save = async () => { const name = f.v.name.trim().replace(/\s+/g, ' '), phone = indianMobile(f.v.phone)!, r = await s.api.post('/resident/family', { flatId: s.flatId, name, relation: f.v.relation.trim(), phone }); return { name, phone, appUrl: r.appUrl ?? '', password: r.password ?? '' }; };
  return (
    <FormDialog title={t.addFamily} saveLabel={t.send} cancelLabel={t.cancel} f={f} close={close} save={save}>
      <Field f={f} k="name" label={t.fullName} autoCapitalize="words" rule={(v) => !v.trim() && t.required} />
      <Field f={f} k="relation" label={t.relation} />
      <Field f={f} k="phone" label={t.mobile} prefix="+91" inputMode="tel" rule={(v) => !indianMobile(v) && t.invalidMobile} />
    </FormDialog>
  );
}
const loginId = (phone: string) => phone.replace('+91', '');
/** The new member's sign-in details, to share. */
function SignInDetails({ m, close }: { m: Rec; close: () => void }) {
  const t = useT(), text = t.familyMessage(m.appUrl, loginId(m.phone), m.password);
  return (
    <Dialog title={t.familyPinTitle(m.name)} icon={<Ic n="check_circle" color={C.success} size={40} />} close={close}
      actions={[{ kind: 'text', icon: 'copy', label: t.copyDetails, onPress: async () => { await setStringAsync(text); toast(t.copied); } }, { icon: 'chat_outlined', label: 'WhatsApp', onPress: () => openUrl(`https://wa.me/${m.phone.replaceAll('+', '')}?text=${encodeURIComponent(text)}`) }]}>
      <T>{t.familyInvited}</T><T sel style={{ marginTop: 12 }}>{`${t.loginId}: ${loginId(m.phone)}\n${t.password}: ${m.password}`}</T>
    </Dialog>
  );
}

const months = (a: string, b: string) => { const x = toDate(a), y = toDate(b); return (y.getFullYear() - x.getFullYear()) * 12 + y.getMonth() - x.getMonth(); };
const clamp = (n: number, hi: number) => Math.min(hi, Math.max(0, n));
/** P2-RNT-05: lease dates, rent, deposit; request renewal or give notice to vacate. */
export function LeaseScreen() {
  const { s, t } = useTenant(), panel = usePanel(), phone = usePhone(), o = useOwner(), flat = s.flatLabel(s.flat), occ = s.occupantId;
  const q = useLoad(async () => {
    const [lease, requests, bills, docs, room] = await Promise.all([
      row(db.from('leases').select('start_date, end_date, monthly_rent, deposit_amount, due_day, grace_days, rent_increase_pct, deposits(received, refunded)').eq('occupant_id', occ).eq('status', 'ACTIVE').maybeSingle()),
      rows(db.from('lease_requests').select('type, requested_date, status, decision_note').eq('flat_id', s.flatId!).order('created_at', { ascending: false }).limit(10)),
      // maintenance on the latest monthly bill, and the signed agreement if the owner uploaded one
      rows(db.from('invoices').select('invoice_items(charge_type, amount)').eq('occupant_id', occ).neq('kind', 'ADHOC').neq('status', 'CANCELLED').order('due_date', { ascending: false }).limit(1)),
      rows(db.from('occupant_documents').select('file_key, file_name').eq('occupant_id', occ).eq('doc_type', 'AGREEMENT').is('deleted_at', null).order('created_at', { ascending: false }).limit(1)),
      rows<Shot>(db.from('room_photos').select('id,stage,place,file_key,created_at').eq('occupant_id', occ).order('created_at')),
    ]);
    return { lease, requests, room, agreement: docs[0], maintenance: (bills[0]?.invoice_items ?? []).filter((x: Rec) => x.charge_type === 'MAINTENANCE').reduce((a: number, x: Rec) => a + num(x.amount), 0) };
  }, 'lease:' + s.flatId);
  return (
    <LoadedPage of={q} title={t.myLease}>
      {({ lease: l, requests, room = [], agreement, maintenance }, reload) => {
        if (!l) return <Frame title={t.myLease} subtitle={flat}><EmptyState icon="description_outlined" art="home" message={t.noLease} /></Frame>;
        const end: string | null = l.end_date, dep = depositOf(l), held = dep ? num(dep.received) - num(dep.refunded) : null, all = end ? months(l.start_date, addDays(end, 1)) : 0, wide = panel - 56 >= 1000;
        const ask = async (type: string, title: string) => {
          const date = await pickDate({ first: addDays(today(), 1), last: addDays(today(), 1100), title, cancel: t.cancel });
          if (!date) return;
          if (await openDialog((close) => <LeaseRequest s={s} type={type} date={date} close={close} />)) await reload();
        };
        const size = phone ? 17 : 22;
        const period = (
          <Card hero gap={12}>
            <Row gap={8}><View style={{ flex: 1 }}><T c="#fff">{t.leasePeriod}</T></View><Chip label={t.active} t="success" /></Row>
            <Row between gap={8}><T s={size} w={600} c="#fff">{fmtDate(l.start_date)}</T><T s={size} w={600} c="#fff">{end ? fmtDate(end) : t.noEndDate}</T></Row>
            {end && <><Bar h={8} color="#fff" value={daysBetween(l.start_date, today()) / Math.max(1, daysBetween(l.start_date, end))} /><T s={13} c="#fff">{`${t.monthsOf(clamp(months(l.start_date, today()), all), all)} · ${t.daysLeft(Math.max(0, daysBetween(today(), end)))}`}</T></>}
          </Card>
        );
        const terms: [string, string][] = [
          [t.monthlyRent, inr(l.monthly_rent)], [t.maintenance, maintenance > 0 ? t.perMonth(inr(maintenance)) : '—'], [t.securityDeposit, held == null ? inr(l.deposit_amount) : `${inr(held)} · ${t.held.toLowerCase()}`],
          [t.rentDueOn, l.due_day == null ? '—' : t.everyMonth(ordinal(l.due_day))], [t.gracePeriod, t.daysCount(l.grace_days ?? 0)], [t.yearlyIncrease, num(l.rent_increase_pct) > 0 ? t.onRenewal(String(num(l.rent_increase_pct))) : '—'], [t.leaseStart, fmtDate(l.start_date)],
        ];
        const termsCard = <Card gap={6}><H2>{t.terms}</H2><View style={{ flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between' }}>{terms.map(([k, v]) => <Row key={k} gap={12} style={{ width: phone ? '100%' : '48%', paddingVertical: 14, borderBottomWidth: 1, borderColor: C.border }}><T s={12} c={C.textMuted}>{k}</T><View style={{ flex: 1 }}><T right w={500}>{v}</T></View></Row>)}</View></Card>;
        const person = (name: string, role: string, grey = false) => <Tile lead={<Initials name={name} size={42} t={grey ? 'neutral' : 'primary'} />} title={name} sub={<T s={12} c={C.textMuted}>{role}</T>} />;
        const people = <Card gap={6}><H2>{t.peopleOnLease}</H2>{person(s.me?.name ?? s.signedInAs, s.isPrimary ? t.primaryTenant : t.familyMember)}<Line />{person(o?.name ?? o?.organization ?? t.owner, o?.name ? `${t.owner} · ${o.organization}` : t.owner, true)}</Card>;
        const moving = <Card gap={12}><H2>{t.movingOut}</H2><T s={13} c={C.textMuted}>{t.movingOutBody}</T><Btn testID="giveNotice" kind="outlined" danger label={t.giveNotice} disabled={!s.isPrimary} onPress={() => ask('VACATE', t.moveOutDate)} /></Card>;
        // P1-OCC-12: the same photos the owner sees
        const photos = room.length > 0 && <View testID="roomPhotos" style={{ gap: 8 }}><SectionTitle>{t.roomPhotos}</SectionTitle><T s={13} c={C.textMuted}>{t.roomPhotosHelp}</T><RoomGrid shots={room} link={(k) => storedLink(s, k)} open={(k) => openStored(s, k)} words={{ came: t.roomIn, left: t.roomOut, none: t.roomNone, add: '', remove: '', again: '', place: t.roomPlace }} /></View>;
        const history = requests.length > 0 && <View style={{ gap: 8 }}><SectionTitle>{t.yourRequests}</SectionTitle>{requests.map((r, i) => <Card key={i} pad={14}><T w={500}>{t.leaseRequest(r.type, fmtDate(r.requested_date), r.status)}</T>{r.decision_note && <T s={13} c={C.textMuted}>{r.decision_note}</T>}</Card>)}</View>;
        return (
          <Frame title={t.myLease} subtitle={flat} wide actions={(agreement || s.isPrimary) && <>{agreement && <Btn kind="outlined" icon="download_outlined" label={t.rentAgreement} onPress={() => openStored(s, agreement.file_key)} />}{s.isPrimary && <Btn testID="renew" label={t.requestRenewal} onPress={() => ask('RENEW', t.newEndDate)} />}</>}>
            <Page>{wide ? <Split flex={[3, 2]} wide top><Col gap={16}>{period}{termsCard}{photos}{history}</Col><Col gap={16}>{people}{moving}</Col></Split> : <>{period}{termsCard}{people}{photos}{moving}{history}</>}</Page>
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
function LeaseRequest({ s, type, date, close }: { s: TenantSession; type: string; date: string; close: (v?: unknown) => void }) {
  const t = useT(), f = useForm({ note: '' });
  return (
    <FormDialog title={`${type === 'RENEW' ? t.requestRenewal : t.giveNotice} · ${fmtDate(date)}`} saveLabel={t.send} cancelLabel={t.cancel} f={f} close={close}
      save={async () => { await s.api.post('/resident/lease-requests', { flatId: s.flatId, type, requestedDate: date, note: f.v.note.trim() }); toast(t.requestSent); }}>
      <Field f={f} k="note" label={t.noteOptional} lines={3} />
    </FormDialog>
  );
}

/** P2-RNT-04: agreement and other documents; upload own ID for review. */
export function DocumentsScreen() {
  const { s, t } = useTenant();
  const q = useLoad(() => rows(db.from('occupant_documents').select('id, doc_type, file_key, file_name, status, created_at').eq('occupant_id', s.occupantId).order('created_at', { ascending: false })), 'documents:' + s.occupantId, { keep: true });
  return (
    <Frame title={t.documents}>
      <Loaded of={q} retry={t.retry}>
        {(docs, reload) => (
          <Narrow>
            <Btn testID="uploadDocument" icon="upload_file" label={t.uploadDocument} onPress={async () => { if (await openDialog((close) => <UploadDocument s={s} close={close} />)) await reload(); }} />
            {!docs.length && <EmptyState icon="folder_outlined" message={t.noDocuments} />}
            {docs.map((d) => <StatusTile key={d.id} icon="insert_drive_file_outlined" title={t.docType(d.doc_type)} sub={`${d.file_name ?? ''} · ${fmtDate(d.created_at)}`} status={<Chip label={t.docStatus(d.status)} t={docTone(d.status)} />} onPress={() => openStored(s, d.file_key)} />)}
          </Narrow>
        )}
      </Loaded>
    </Frame>
  );
}
function UploadDocument({ s, close }: { s: TenantSession; close: (v?: unknown) => void }) {
  const t = useT(), f = useForm({ type: 'ID_PROOF' }), [file, setFile] = useState<{ key: string; name: string } | null>(null);
  return (
    <FormDialog title={t.uploadDocument} saveLabel={t.submit} cancelLabel={t.cancel} f={f} close={close} off={!file} save={() => s.api.post('/resident/documents', { flatId: s.flatId, docType: f.v.type, fileKey: file!.key, fileName: file!.name })}>
      <SelectField f={f} k="type" label={t.documents} options={['ID_PROOF', 'OTHER'].map((v) => ({ value: v, label: t.docType(v) }))} />
      <Btn testID="pickDocument" kind="outlined" icon="attach_file" label={file?.name ?? t.uploadDocument} onPress={async () => { const r = await pickAndUpload(s.api, 'documents'); if (r) setFile(r); }} />
    </FormDialog>
  );
}
