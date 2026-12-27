// Port of resident_app/lib/screens/profile_screen.dart: KYC details and documents (ADR-027, ADR-036).
import React, { useRef, useState } from 'react';
import { View } from 'react-native';
import { fmtDate, indianMobile, today } from '../core/format';
import { pickFile, readQr } from '../device';
import { Btn, Card, Chip, Detail, IconBtn, Line, Row, SectionTitle, T } from '../ui/base';
import { DateField, Field, FormDialog, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { Loaded, useLoad } from '../ui/loaded';
import { act, confirm, openDialog, toast } from '../ui/overlay';
import { useReveal } from '../ui/scroller';
import { C } from '../ui/theme';
import { KycBanner } from './home';
import { db, row, rows, type Rec, type TenantSession } from './session';
import { docTone, Frame, Narrow, openStored, pickAndUpload, StatusTile, store, useT, useTenant, type Texts } from './ui';

/** The four KYC documents a tenant uploads; the owner reviews them on the flat page. */
export const kycDocs = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];
/** Also accepted, not required. */
const optionalDocs = ['PASSPORT'];

/** The tenant's occupant row and their live KYC documents (RLS: own rows only). */
export async function loadKyc(occupant: string): Promise<{ occ: Rec; docs: Record<string, Rec> }> {
  const [occ, docs] = await Promise.all([
    row(db.from('occupants').select('name, phone, email, permanent_address, occupation, members_count, emergency_contact, profile_submitted_at, date_of_birth, gender, kyc_status, kyc_reject_reason').eq('id', occupant).single()),
    rows(db.from('occupant_documents').select('id, doc_type, file_key, file_name, id_last4, status').eq('occupant_id', occupant).is('deleted_at', null).in('doc_type', [...kycDocs, ...optionalDocs])),
  ]);
  return { occ: occ!, docs: Object.fromEntries(docs.map((d) => [d.doc_type, d])) };
}
/** ADR-036: warn before a change that sends an approved KYC back to the owner. */
const askReapproval = (t: Texts) => confirm({ title: t.kycVerified, body: t.reapprovalWarning, ok: t.continueLabel, cancel: t.cancel });

export function ProfileScreen() {
  const { s, t } = useTenant(), q = useLoad(() => loadKyc(s.occupantId), 'kyc:' + s.flatId);
  return (
    <Frame title={t.myProfile}>
      <Loaded of={q} retry={t.retry}>{({ occ, docs }, reload) => <Narrow><Profile key={s.flatId} s={s} occ={occ} docs={docs} reload={reload} /></Narrow>}</Loaded>
    </Frame>
  );
}
function Profile({ s, occ, docs, reload }: { s: TenantSession; occ: Rec; docs: Record<string, Rec>; reload: () => Promise<void> }) {
  const t = useT(), reveal = useReveal(), next = useRef<React.ComponentRef<typeof View>>(null), status = occ.kyc_status ?? 'NOT_SUBMITTED';
  return (
    <>
      <KycBanner status={status} reason={occ.kyc_reject_reason} />
      {status === 'NOT_SUBMITTED' && <T s={12} c={C.textMuted}>{t.kycIntro}</T>}
      <SectionTitle>{t.yourDetails}</SectionTitle>
      {/* after the details are saved the page scrolls to the documents, the next step */}
      <Details s={s} occ={occ} reload={reload} onSaved={async () => { await reload(); setTimeout(() => reveal(next.current), 100); }} />
      <View ref={next} collapsable={false}><SectionTitle>{t.kycDocuments}</SectionTitle></View>
      {kycDocs.map((type) => <DocCard key={type} s={s} type={type} doc={docs[type]} reload={reload} approved={status === 'APPROVED'} />)}
      <SectionTitle>{t.optionalDocuments}</SectionTitle>
      {optionalDocs.map((type) => <DocCard key={type} s={s} type={type} doc={docs[type]} reload={reload} />)}
    </>
  );
}

const ten = (p?: string | null) => (p ?? '').replace('+91', '');
function Details({ s, occ, reload, onSaved }: { s: TenantSession; occ: Rec; reload: () => Promise<void>; onSaved: () => Promise<void> }) {
  const t = useT(), e = occ.emergency_contact ?? {}, [editing, setEditing] = useState(occ.profile_submitted_at == null);
  const f = useForm({ name: occ.name ?? '', phone: ten(occ.phone), email: occ.email ?? '', address: occ.permanent_address ?? '', occupation: occ.occupation ?? '', members: String(occ.members_count ?? 1), eName: e.name ?? '', ePhone: ten(e.phone), dob: (occ.date_of_birth ?? null) as string | null, gender: (occ.gender || null) as string | null });
  const phoneRule = (v: string) => !!v.trim() && !indianMobile(v) && t.phoneInvalid;
  const save = async () => {
    if (!f.ok()) return toast(t.fixHighlighted); // the wrong field may be off screen
    const v = f.v;
    await s.api.post('/resident/profile', { flatId: s.flatId, name: v.name.trim(), phone: indianMobile(v.phone), email: v.email.trim(), permanentAddress: v.address.trim(), occupation: v.occupation.trim(), membersCount: parseInt(v.members, 10), emergencyName: v.eName.trim(), emergencyPhone: indianMobile(v.ePhone), dateOfBirth: v.dob, gender: v.gender ?? '' });
    setEditing(false); toast(t.detailsSaved);
    await onSaved();
  };
  /** ADR-027: an Aadhaar photo; its QR code fills in the form and the photo is kept as the Aadhaar document. */
  const autofill = async () => {
    const file = await pickFile('.jpg,.jpeg,.png');
    if (!file) return;
    const up = await store(s.api, 'documents', file);
    let a: Rec | null = null;
    await act(async () => { a = await s.api.post('/kyc/aadhaar-qr', { text: (await readQr(file)) || '-' }); }); // no code found: the server's message says what to do
    const d = a as Rec | null;
    await s.api.post('/resident/documents', { flatId: s.flatId, docType: 'AADHAAR', fileKey: up.key, fileName: up.name, idLast4: d?.last4 ?? '' });
    if (d) {
      f.set({ ...(d.name ? { name: d.name } : {}), ...(d.address ? { address: d.address } : {}), dob: d.dateOfBirth ?? f.v.dob, gender: d.gender ?? f.v.gender });
      toast(t.aadhaarFilled);
    }
    await reload();
  };
  if (!editing) return <DetailsSummary occ={occ} onEdit={async () => { if (occ.kyc_status !== 'APPROVED' || (await askReapproval(t))) setEditing(true); }} />;
  return (
    <Card pad={16} gap={14}>
      <View style={{ gap: 6 }}><Btn testID="autofill" kind="outlined" icon="qr_code_scanner" label={t.autofillAadhaar} onPress={autofill} /><T s={12} c={C.textMuted}>{t.autofillHint}</T></View>
      <Field f={f} k="name" label={t.name} autoCapitalize="words" rule={(v) => !v.trim() && t.required} />
      <Field f={f} k="phone" label={t.phone} prefix="+91" inputMode="tel" rule={phoneRule} />
      <Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" />
      <Field f={f} k="address" label={t.permanentAddress} lines={3} />
      <Row top gap={12}>
        <View style={{ flex: 1 }}><DateField f={f} k="dob" label={t.dateOfBirth} first="1900-01-01" last={today()} start="1995-01-01" /></View>
        <View style={{ flex: 1 }}><SelectField f={f} k="gender" label={t.gender} options={['M', 'F', 'T'].map((g) => ({ value: g, label: t.genderName(g) }))} /></View>
      </Row>
      <Field f={f} k="occupation" label={t.occupation} />
      <Field f={f} k="members" label={t.membersCount} inputMode="numeric" rule={(v) => !(/^\d+$/.test(v.trim()) && +v >= 1) && t.required} />
      <Field f={f} k="eName" label={t.emergencyName} autoCapitalize="words" />
      <Field f={f} k="ePhone" label={t.emergencyPhone} prefix="+91" inputMode="tel" rule={phoneRule} />
      <Btn testID="saveDetails" label={t.saveDetails} onPress={save} />
    </Card>
  );
}
/** The saved details, read-only, with an Edit button. */
export function DetailsSummary({ occ, onEdit }: { occ: Rec; onEdit: () => unknown }) {
  const t = useT(), e = occ.emergency_contact ?? {}, v = (x: unknown) => (x == null || !String(x).trim() ? '—' : String(x));
  const facts: [string, string][] = [
    [t.name, v(occ.name)], [t.phone, v(occ.phone)], [t.email, v(occ.email)], [t.permanentAddress, v(occ.permanent_address)], [t.dateOfBirth, occ.date_of_birth ? fmtDate(occ.date_of_birth) : '—'], [t.gender, occ.gender ? t.genderName(occ.gender) : '—'],
    [t.occupation, v(occ.occupation)], [t.membersCount, v(occ.members_count)], [t.emergencyName, v([e.name, e.phone].filter(Boolean).join(' · '))],
  ];
  return (
    <Card pad={16}>
      <Row gap={8}><Ic n="check_circle" color={C.success} /><View style={{ flex: 1 }}><T w={500}>{t.detailsSaved}</T></View><Btn testID="editDetails" kind="text" icon="edit_outlined" label={t.editDetails} onPress={onEdit} /></Row>
      <Line v={10} />{facts.map(([k, x]) => <Detail key={k} k={k} v={x} kw={140} ks={13} />)}
    </Card>
  );
}

const ID4 = /^[0-9A-Za-z]{4}$/, DOC_ICON: Record<string, string> = { PHOTO: 'face_outlined', SIGNATURE: 'draw_outlined' };
/** One KYC document: status, open, and upload / replace (Aadhaar, PAN and passport also ask for the last 4 characters). */
function DocCard({ s, type, doc, reload, approved }: { s: TenantSession; type: string; doc?: Rec; reload: () => Promise<void>; approved?: boolean }) {
  const t = useT(), numbered = ['AADHAAR', 'PAN', 'PASSPORT'].includes(type);
  const upload = async () => {
    if (approved && !(await askReapproval(t))) return;
    let last4: string | undefined;
    if (numbered && !(last4 = await openDialog<string>((close) => <Last4 title={t.docType(type)} close={close} />))) return;
    const f = await pickAndUpload(s.api, 'documents', type === 'PHOTO' || type === 'SIGNATURE');
    if (!f) return;
    await s.api.post('/resident/documents', { flatId: s.flatId, docType: type, fileKey: f.key, fileName: f.name, ...(numbered ? { idLast4: last4 } : {}) });
    await reload();
  };
  return (
    <StatusTile icon={DOC_ICON[type] ?? 'badge_outlined'} title={t.docType(type)} sub={doc ? [doc.id_last4 && `XXXX ${doc.id_last4}`, doc.file_name].filter(Boolean).join(' · ') : t.notUploaded} onPress={doc ? () => openStored(s, doc.file_key) : undefined}
      status={doc && <Chip label={t.docStatus(doc.status)} t={docTone(doc.status)} />} action={<IconBtn testID={'doc-' + type} n={doc ? 'refresh' : 'upload_file'} label={doc ? t.replace : t.upload} onPress={upload} />} />
  );
}
function Last4({ title, close }: { title: string; close: (v?: string) => void }) {
  const t = useT(), f = useForm({ last4: '' });
  return <FormDialog title={title} saveLabel={t.next} cancelLabel={t.cancel} f={f} close={close} save={async () => f.v.last4.trim().toUpperCase()}><T>{t.last4Hint}</T><Field f={f} k="last4" label={t.last4} maxLength={4} autoCapitalize="characters" rule={(v) => !ID4.test(v.trim()) && t.last4Hint} /></FormDialog>;
}
