// Port of admin_web/lib/screens/occupant_kyc.dart (ADR-036): one tenant's details and documents, and the owner's single decision on the KYC.
import React from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, row, rows } from '../core/session';
import { call } from '../ui/call';
import { Btn, Card, Chip, Col, Detail, IconBtn, Line, Row, T } from '../ui/base';
import { Field, FormDialog, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { confirm, Dialog, openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, R, tone, usePhone, type Tone } from '../ui/theme';
import { AgreementStatusLine } from './agreement';
import { documentDialog, occupantDialog, shareLogin } from './occupant_dialogs';
import { PoliceStatusLine } from './police';
import { downloadStored, ExtrasTile, Frame, Load, openStored, Page, PhoneActions, t, useActions, useOwner, write } from './ui';

/** What the tenant must provide (passport and police verification are optional). */
const KYC_DOCS = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];
export function KycChip({ o }: { o: Rec }) {
  const [label, tn]: [string, Tone] = o.kyc_status === 'SUBMITTED' ? [t.kycToReview, 'warning'] : o.kyc_status === 'APPROVED' ? [t.kycVerified, 'success'] : o.kyc_status === 'REJECTED' ? [t.kycRejectedChip, 'danger'] : [t.kycPending, 'neutral'];
  return <Chip label={label} t={tn} />;
}
/** A rejection always needs a reason. `k` names the field. */
export function RejectDialog({ title, hint, k, close, send }: { title: string; hint: string; k: string; close: (v?: any) => void; send: (reason: string) => Promise<unknown> }) {
  const f = useForm<Rec>({ [k]: '' });
  return <FormDialog title={title} saveLabel={title} danger close={close} f={f} save={() => send(f.v[k].trim())}><Field f={f} k={k} label={t.rejectReasonLabel} placeholder={hint} lines={3} maxLength={300} rule={(v) => !v.trim() && t.required} /></FormDialog>;
}
/** The KYC state, with Approve / Reject while it waits for review. */
export function KycReviewCard({ o, onDone }: { o: Rec; onDone: () => unknown }) {
  const s = o.kyc_status ?? 'NOT_SUBMITTED', send = (body: Rec) => api.post(`/occupants/${o.id}/kyc/review`, body);
  const [tn, icon, text]: [Tone, string, string] = s === 'SUBMITTED' ? ['warning', 'hourglass_top', t.kycWaitingReview] : s === 'APPROVED' ? ['success', 'verified', t.kycApprovedOn(fmtDate(o.kyc_reviewed_at))] : s === 'REJECTED' ? ['danger', 'cancel_outlined', t.kycRejectedWith(o.kyc_reject_reason ?? '')] : ['neutral', 'pending_outlined', t.kycNotSubmitted];
  const approve = async () => { if ((await confirm({ title: t.approveKyc, body: t.approveKycConfirm(o.name), ok: t.approveKyc, cancel: t.cancel })) && (await write(() => send({ approve: true })))) await onDone(); };
  const reject = async () => { if (await openDialog((close) => <RejectDialog title={t.rejectKyc} hint={t.rejectReasonHint} k="rejectReason" close={close} send={(reason) => send({ approve: false, reason })} />)) await onDone(); };
  return (
    <Row wrap gap={12} style={{ padding: 14, borderRadius: R.md, backgroundColor: tone[tn][1] }}>
      <Row gap={8} style={{ flexShrink: 1 }}><Ic n={icon} size={24} color={tone[tn][0]} /><T w={600} c={tone[tn][0]} style={{ flexShrink: 1 }}>{text}</T></Row>
      {s === 'SUBMITTED' && <><Btn testID="approveKyc" icon="check" label={t.approveKyc} onPress={() => void approve()} /><Btn testID="rejectKyc" kind="outlined" danger icon="close" label={t.rejectKyc} onPress={() => void reject()} /></>}
    </Row>
  );
}
/** All details, police verification, rent agreement and the documents folder. */
export function TenantProfile({ id }: { id: string }) {
  const q = useLoad(async () => {
    const [o, docs] = await Promise.all([row(db.from('occupants').select().eq('id', id).single()), rows(db.from('occupant_documents').select().eq('occupant_id', id).is('deleted_at', null).order('created_at', { ascending: false }))]);
    return { o: o!, docs };
  }, 'profile:' + id, { keep: true });
  return (
    <Load of={q}>
      {({ o, docs }, reload) => {
        const e = o.emergency_contact ?? {}, list: [string, Rec | null][] = [...KYC_DOCS.filter((x) => !docs.some((d) => d.doc_type === x)).map((x) => [x, null] as [string, null]), ...docs.map((d) => [d.doc_type, d] as [string, Rec])];
        const facts: [string, unknown][] = [[t.fullName, o.name], [t.dateOfBirth, o.date_of_birth && fmtDate(o.date_of_birth)], [t.gender, o.gender && t.enumLabel(o.gender)], [t.mobile, o.phone], [t.email, o.email], [t.occupation, o.occupation], [t.permanentAddress, o.permanent_address], [t.membersCount, o.members_count], [t.emergencyContact, [e.name, e.phone].filter(Boolean).join(' · ')]];
        if (o.profile_submitted_at) facts.push([t.submittedOn, fmtDate(o.profile_submitted_at)]);
        return (
          <Col gap={8}>
            <KycReviewCard o={o} onDone={reload} />
            <Row gap={8}><View style={{ flex: 1 }}><T w={600}>{t.personalDetails}</T></View><Btn kind="text" icon="edit_outlined" label={t.edit} onPress={() => void occupantDialog({ occupant: o }).then((ok) => (ok ? reload() : undefined))} /></Row>
            {facts.map(([k, v]) => <Detail key={k} k={k} v={v == null || v === '' ? '—' : String(v)} />)}
            <Line v={8} /><PoliceStatusLine occupantId={id} /><AgreementStatusLine occupantId={id} /><Line v={8} />
            <Row gap={8}><Ic n="folder_outlined" size={22} color={C.primary} /><View style={{ flex: 1 }}><T w={600}>{`${t.documents} (${docs.length})`}</T></View><Btn kind="text" icon="upload_file" label={t.addDocument} onPress={() => void documentDialog(id).then((ok) => (ok ? reload() : undefined))} /></Row>
            {list.map(([type, d], i) => (
              <ExtrasTile key={i} icon={<Ic n={d ? 'description' : 'insert_drive_file_outlined'} size={24} color={d ? C.primary : C.textMuted} />} title={t.enumLabel(type)} sub={d ? [d.id_last4 && `XXXX ${d.id_last4}`, d.file_name, fmtDate(d.created_at)].filter(Boolean).join(' · ') : t.notUploaded}
                extras={d && <><Chip label={t.enumLabel(d.status)} t={d.status === 'APPROVED' ? 'success' : d.status === 'REJECTED' ? 'danger' : 'warning'} /><IconBtn n="open_in_new" label={t.open} onPress={() => openStored(d.file_key)} /><IconBtn n="download_outlined" label={t.download} onPress={() => downloadStored(d.file_key, d.file_name ?? `${type}.${d.file_key.split('.').pop()}`)} /></>} />
            ))}
          </Col>
        );
      }}
    </Load>
  );
}
/** P1-OCC-01: one tenant's page, opened from the Occupants list. */
export function OccupantScreen() {
  const { nav } = useOwner(), { id } = usePage(), q = useLoad(async () => (await row(db.from('occupants').select('name,phone,flat_id,status').eq('id', id).single()))!, 'occupant:' + id, { keep: true });
  return <Load of={q} title={t.tenantProfile}>{(o) => <Person o={o} id={id} openFlat={() => nav.push('/flats/' + o.flat_id)} back={() => { nav.back(); }} />}</Load>;
}
function Person({ o, id, openFlat, back }: { o: Rec; id: string; openFlat: () => void; back: () => void }) {
  const phone = usePhone(), actions = <>{o.phone && <Btn kind="outlined" icon="call_outlined" label={t.callTip} onPress={() => call(o.phone, o.name, t)} />}{o.status === 'ACTIVE' && o.phone && <Btn testID="shareLogin" kind="outlined" icon="vpn_key" label={t.shareLogin} onPress={() => shareLogin(id, o)} />}<Btn icon="door_front_door_outlined" label={t.openFlat} onPress={openFlat} /></>;
  return (
    <Frame title={o.name} actions={useActions(actions)}>
      <Page><PhoneActions>{actions}</PhoneActions>{!phone && <Btn kind="text" testID="occupantBack" icon="arrow_back" label={t.back} style={{ alignSelf: 'flex-start' }} onPress={back} />}<Card><TenantProfile id={id} /></Card></Page>
    </Frame>
  );
}
/** The same profile over the flat's page. */
export const showKyc = (id: string) => openDialog((close) => <Dialog title={t.tenantProfile} width={680} close={() => close()} actions={[{ label: t.close, onPress: () => close() }]}><TenantProfile id={id} /></Dialog>);
