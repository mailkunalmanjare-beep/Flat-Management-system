// Port of resident_app/lib/screens/police_screen.dart (P2-RNT-10, ADR-043): the main tenant applies; the verification team decides.
import React, { useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { fmtDate, indianMobile, today } from '../core/format';
import { Btn, Card, Chip, Detail, H2, IconBtn, Line, Row, T, Tile } from '../ui/base';
import { Bind, Check, DateField, Field, SelectField, useForm, type FormState } from '../ui/form';
import { Ic } from '../ui/icons';
import { Loaded, useLoad } from '../ui/loaded';
import { toast } from '../ui/overlay';
import { C } from '../ui/theme';
import type { Rec } from './session';
import { docTone, Frame, Narrow, openStored, pickAndUpload, useT, useTenant } from './ui';

/** The 28 states and 8 union territories (Country: India). */
export const indianStates = [
  'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chandigarh', 'Chhattisgarh', 'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jammu and Kashmir',
  'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Lakshadweep', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha', 'Puducherry', 'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura',
  'Uttar Pradesh', 'Uttarakhand', 'West Bengal',
];
const occupations = ['Service', 'Business', 'Self-employed', 'Professional', 'Student', 'Homemaker', 'Retired', 'Other'];
const relationships = ['Spouse', 'Son', 'Daughter', 'Father', 'Mother', 'Brother', 'Sister', 'Other'];
const idTypes = ['AADHAAR', 'PAN', 'PASSPORT', 'VOTER_ID', 'DRIVING_LICENCE'];
const opts = (l: string[], name: (v: string) => string = (v) => v) => l.map((v) => ({ value: v, label: name(v) }));

export function PoliceScreen() {
  const { s, t } = useTenant(), [editing, setEditing] = useState(false);
  const q = useLoad(() => (s.isPrimary ? s.api.get('/resident/police-verification', { flatId: s.flatId! }) : Promise.resolve({})), `police:${s.flatId}:${editing}`);
  return (
    <Frame title={t.policeVerification} subtitle={t.policeSubtitle}>
      {!s.isPrimary ? <Narrow><Card pad={14}><Tile icon="info_outline" title={t.policeMainTenantOnly} /></Card></Narrow> : (
        <Loaded<Rec> of={q} retry={t.retry}>
          {({ application: a, prefill }) => editing ? <Narrow><PoliceForm prefill={prefill} previous={a} onDone={() => setEditing(false)} /></Narrow> : (
            <Narrow>
              {!a ? (
                <Card gap={14}><Ic n="local_police_outlined" size={40} color={C.primary} /><T>{t.policeIntro}</T><Btn testID="applyPolice" icon="edit_note" label={t.policeApply} style={{ alignSelf: 'flex-start' }} onPress={() => setEditing(true)} /></Card>
              ) : <>
                <Card pad={16} gap={10}>
                  <Row gap={8}><View style={{ flex: 1 }}><H2>{t.policeVerification}</H2></View><Chip label={t.policeAppStatus(a.status)} t={docTone(a.status)} /></Row>
                  <T>{a.status === 'APPROVED' ? t.policeApprovedBody : a.status === 'REJECTED' ? t.policeRejectedBody(a.rejectReason ?? '') : t.policeSubmittedBody(fmtDate(a.submittedAt))}</T>
                  {a.status === 'APPROVED' && a.certificateKey && <Btn testID="downloadCertificate" icon="download" label={t.downloadCertificate} style={{ alignSelf: 'flex-start' }} onPress={() => openStored(s, a.certificateKey)} />}
                  {a.status === 'REJECTED' && <Btn testID="resubmitPolice" icon="edit" label={t.policeEditResubmit} style={{ alignSelf: 'flex-start' }} onPress={() => setEditing(true)} />}
                </Card>
                <PoliceSummary d={a.details} />
              </>}
            </Narrow>
          )}
        </Loaded>
      )}
    </Frame>
  );
}
/** Read-only view of what was sent. */
function PoliceSummary({ d }: { d: Rec }) {
  const t = useT(), p = d.personal, join = (l: unknown[], by: string) => l.filter(Boolean).join(by) || '—';
  const addr = (a?: Rec | null) => join([a?.houseNo, a?.street, a?.colony, a?.city, a?.tehsil, a?.district, a?.state, a?.pincode], ', ');
  const facts: [string, string][] = [
    [t.name, join([p.firstName, p.middleName, p.lastName], ' ')], [t.policeRelative, `${t.relationType(p.relationType)} ${p.relativeName}`], [t.phone, p.mobile], [t.dateOfBirth, fmtDate(p.dateOfBirth)], [t.gender, t.genderName(p.gender)], [t.occupation, p.occupation],
    [t.policePurpose, t.tenancyPurpose(p.purpose)], [t.presentAddress, addr(d.present)], [t.previousAddress, addr(d.previous)], [t.permanentAddress, addr(d.permanent)], [t.idDocument, `${t.idTypeName(d.idType)} ·· ${d.idLast4}`],
    [t.family, join((d.family ?? []).map((f: Rec) => `${f.firstName} (${f.relationship})`), ', ')],
  ];
  return <Card pad={16}>{facts.map(([k, v]) => <Detail key={k} k={k} v={v} />)}</Card>;
}

const ADDR = ['houseNo', 'street', 'colony', 'city', 'tehsil', 'district', 'policeStation', 'pincode'], blank = (v: unknown) => String(v ?? '').trim() || null;
const addrForm = (p: string, a?: Rec | null): Rec => ({ ...Object.fromEntries(ADDR.map((k) => [p + k, a?.[k] ?? ''])), [p + 'state']: indianStates.includes(a?.state) ? a!.state : null, [p + 'from']: a?.from ?? null, [p + 'to']: a?.to ?? null });
const addrJson = (p: string, v: Rec): Rec => ({ ...Object.fromEntries(ADDR.map((k) => [k, blank(v[p + k])])), state: v[p + 'state'], from: v[p + 'from'], to: v[p + 'to'] });
const addrEmpty = (p: string, v: Rec) => ADDR.every((k) => !blank(v[p + k])) && !v[p + 'state'];
const memberForm = (p: string, m?: Rec): Rec => ({ [p + 'first']: m?.firstName ?? '', [p + 'last']: m?.lastName ?? '', [p + 'mobile']: (m?.mobile ?? '').replace('+91', ''), [p + 'last4']: m?.idLast4 ?? '', [p + 'relationship']: m?.relationship ?? null, [p + 'idType']: m?.idType ?? null, [p + 'dob']: m?.dateOfBirth ?? null });

/** Starting values of the four steps, from a rejected application or what is known about the tenant. */
export function policeForm(prefill: Rec, previous?: Rec | null): { steps: Rec[]; members: number[] } {
  const d = previous?.details ?? {}, p = d.personal ?? {}, names = (prefill.name ?? '').trim().split(/\s+/), family: Rec[] = d.family ?? [];
  return {
    members: family.map((_, i) => i),
    steps: [
      { first: p.firstName ?? names[0], middle: p.middleName ?? (names.length > 2 ? names.slice(1, -1).join(' ') : ''), last: p.lastName ?? (names.length > 1 ? names.at(-1) : ''), relative: p.relativeName ?? '', mobile: (p.mobile ?? prefill.phone ?? '').replace('+91', ''), relationType: p.relationType ?? null, purpose: p.purpose ?? 'RESIDENTIAL', occupation: p.occupation ?? null, gender: p.gender ?? prefill.gender ?? null, dob: p.dateOfBirth ?? prefill.dateOfBirth ?? null },
      { ...addrForm('now_', d.present ?? { houseNo: prefill.flat, street: prefill.address, city: prefill.city, state: prefill.state, pincode: prefill.pincode }), ...addrForm('old_', d.previous), ...addrForm('home_', d.permanent), same: false },
      Object.assign({}, ...family.map((m, i) => memberForm(`m${i}_`, m))),
      { idType: d.idType ?? null, idLast4: d.idLast4 ?? '', photoKey: previous?.photoKey ?? null, idDocKey: previous?.idDocKey ?? null },
    ],
  };
}
/** The request body. */
export function policeBody(flatId: string | null, [p, a, f, d]: Rec[], members: number[]): Rec {
  return {
    flatId, photoKey: d.photoKey, idDocKey: d.idDocKey,
    details: {
      personal: { firstName: p.first.trim(), middleName: blank(p.middle), lastName: blank(p.last), relativeName: p.relative.trim(), relationType: p.relationType, mobile: indianMobile(p.mobile), purpose: p.purpose, occupation: p.occupation, gender: p.gender, dateOfBirth: p.dob },
      present: addrJson('now_', a), previous: addrEmpty('old_', a) ? null : addrJson('old_', a), permanent: addrJson(a.same ? 'now_' : 'home_', a),
      family: members.map((i) => ({ firstName: f[`m${i}_first`].trim(), lastName: blank(f[`m${i}_last`]), relationship: f[`m${i}_relationship`], dateOfBirth: f[`m${i}_dob`], mobile: blank(f[`m${i}_mobile`]) && indianMobile(f[`m${i}_mobile`]), idType: f[`m${i}_idType`], idLast4: blank(f[`m${i}_last4`])?.toUpperCase() ?? null })),
      idType: d.idType, idLast4: d.idLast4.trim().toUpperCase(),
    },
  };
}

/** The 4-step application (personal · addresses · family · documents), modelled on the state police form. */
export function PoliceForm({ prefill, previous, onDone }: { prefill: Rec; previous?: Rec | null; onDone: () => void }) {
  const { s, t } = useTenant(), [start] = useState(() => policeForm(prefill, previous)), [step, setStep] = useState(0), [members, setMembers] = useState(start.members), [sure, setSure] = useState(false);
  const p = useForm(start.steps[0]), a = useForm(start.steps[1]), m = useForm(start.steps[2]), d = useForm(start.steps[3]), forms = [p, a, m, d];
  const req = (v: any) => !String(v ?? '').trim() && t.required, mobile = (v: string) => !!v.trim() && !indianMobile(v) && t.phoneInvalid, id4 = (v: string) => !/^[0-9A-Za-z]{4}$/.test(v.trim()) && t.idLast4Rule;
  const submit = async () => {
    const bad = forms.findIndex((f) => !f.ok());
    if (bad >= 0) { setStep(bad); setTimeout(() => forms[bad].ok(), 50); return toast(t.fixHighlighted); } // again once the step is open, to scroll to the field
    if (!sure) return toast(t.policeConfirmNeeded);
    await s.api.post('/resident/police-verification', policeBody(s.flatId, forms.map((f) => f.v), members));
    toast(t.policeSubmitted); onDone();
  };
  const address = (pre: string, need: boolean, dates = false) => {
    const rule = need ? req : undefined;
    return (
      <>
        <Field f={a} k={pre + 'houseNo'} label={t.houseNo} /><Field f={a} k={pre + 'street'} label={t.streetName} /><Field f={a} k={pre + 'colony'} label={t.colony} /><Field f={a} k={pre + 'city'} label={t.cityTown + ' *'} rule={rule} /><Field f={a} k={pre + 'tehsil'} label={t.tehsil} />
        <SelectField f={a} k={pre + 'state'} label={t.stateName + ' *'} options={opts(indianStates)} rule={rule} /><Field f={a} k={pre + 'district'} label={t.district + ' *'} rule={rule} /><Field f={a} k={pre + 'policeStation'} label={t.policeStation + ' *'} rule={rule} />
        <Field f={a} k={pre + 'pincode'} label={t.pincode} inputMode="numeric" maxLength={6} rule={(v) => !!v.trim() && !/^[1-9]\d{5}$/.test(v.trim()) && t.invalidPincode} />
        {dates && <><DateField f={a} k={pre + 'from'} label={t.dateOfOccupancy} last={today()} /><DateField f={a} k={pre + 'to'} label={t.dateOfLeaving} last={today()} /></>}
      </>
    );
  };
  const part = (i: number, title: string, body: ReactNode) => (
    <View key={i}>
      <Pressable testID={'policeStep' + i} role="button" aria-expanded={step === i} onPress={() => setStep(i)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 56 }}>
        <View style={{ width: 28, height: 28, borderRadius: 14, alignItems: 'center', justifyContent: 'center', backgroundColor: step >= i ? C.primary : C.textMuted }}>{step > i ? <Ic n="check" size={16} color="#fff" /> : <T s={13} w={600} c="#fff">{i + 1}</T>}</View>
        <View style={{ flex: 1 }}><T w={500}>{title}</T></View>
      </Pressable>
      <View style={{ display: step === i ? 'flex' : 'none', gap: 14, paddingTop: 8, paddingBottom: 16 }}>
        {body}
        <Row gap={8}>
          <Btn testID={'policeNext' + i} label={i === 3 ? t.policeSubmit : t.next} onPress={i === 3 ? submit : () => { if (forms[i].ok()) setStep(i + 1); }} />
          <Btn kind="text" label={i === 0 ? t.cancel : t.back} onPress={i === 0 ? onDone : () => setStep(i - 1)} />
        </Row>
      </View>
    </View>
  );
  const last = today(), dob = { first: '1920-01-01', last, start: `${+last.slice(0, 4) - 25}-01-01` };
  return (
    <>
      {part(0, t.personalInfo, <>
        <Field f={p} k="first" label={t.firstName + ' *'} rule={req} /><Field f={p} k="middle" label={t.middleName} /><Field f={p} k="last" label={t.lastName} />
        <SelectField f={p} k="relationType" label={t.policeRelationType + ' *'} options={opts(['S_O', 'D_O', 'W_O', 'C_O'], t.relationType)} rule={req} /><Field f={p} k="relative" label={t.policeRelative + ' *'} rule={req} />
        <Field f={p} k="mobile" label={t.phone + ' *'} prefix="+91" inputMode="tel" rule={(v) => req(v) || mobile(v)} />
        <SelectField f={p} k="purpose" label={t.policePurpose + ' *'} options={opts(['RESIDENTIAL', 'COMMERCIAL'], t.tenancyPurpose)} rule={req} /><SelectField f={p} k="occupation" label={t.occupation + ' *'} options={opts(occupations)} rule={req} />
        <SelectField f={p} k="gender" label={t.gender + ' *'} options={opts(['M', 'F', 'T'], t.genderName)} rule={req} /><DateField f={p} k="dob" label={t.dateOfBirth + ' *'} {...dob} rule={req} />
      </>)}
      {part(1, t.addresses, <>
        <T w={600}>{t.presentAddress}</T>{address('now_', true)}<Line v={8} />
        <T w={600}>{`${t.previousAddress} (${t.optional})`}</T>{address('old_', false, true)}<Line v={8} />
        <T w={600}>{t.permanentAddress}</T><Check testID="sameAddress" on={a.v.same} onChange={(same) => a.set({ same })} label={t.sameAsPresent} />{!a.v.same && address('home_', true)}
      </>)}
      {part(2, t.familyMembers, <>
        <T c={C.textMuted}>{t.familyHelp}</T>
        {members.map((id, i) => <Member key={id} f={m} pre={`m${id}_`} n={i + 1} dob={dob} req={req} mobile={mobile} id4={id4} onRemove={() => setMembers(members.filter((x) => x !== id))} />)}
        <Btn testID="addMember" kind="outlined" icon="person_add_alt" label={t.addMember} disabled={members.length >= 20} style={{ alignSelf: 'flex-start' }} onPress={() => { const id = Math.max(-1, ...members) + 1; m.set(memberForm(`m${id}_`)); setMembers([...members, id]); }} />
      </>)}
      {part(3, t.documentsAndSubmit, <>
        <SelectField f={d} k="idType" label={t.idDocument + ' *'} options={opts(idTypes, t.idTypeName)} rule={req} /><Field f={d} k="idLast4" label={t.idLast4 + ' *'} maxLength={4} autoCapitalize="characters" rule={id4} />
        <FileRow f={d} k="photoKey" title={t.tenantPhoto + ' *'} hint={t.imageRule} photo /><FileRow f={d} k="idDocKey" title={t.idScan + ' *'} hint={t.fileRule} />
        <Check testID="policeConfirm" on={sure} onChange={setSure} label={t.policeDeclaration} />
      </>)}
    </>
  );
}
type MemberProps = { f: FormState<any>; pre: string; n: number; dob: { first: string; last: string; start: string }; req: (v: any) => any; mobile: (v: string) => any; id4: (v: string) => any; onRemove: () => void };
function Member({ f, pre, n, dob, req, mobile, id4, onRemove }: MemberProps) {
  const t = useT();
  return (
    <Card pad={14} gap={14}>
      <Row><View style={{ flex: 1 }}><T w={600}>{`${t.member} ${n}`}</T></View><IconBtn n="delete_outline" label={t.remove} onPress={onRemove} /></Row>
      <Field f={f} k={pre + 'first'} label={t.firstName + ' *'} rule={req} /><Field f={f} k={pre + 'last'} label={t.lastName} /><SelectField f={f} k={pre + 'relationship'} label={t.relationship + ' *'} options={opts(relationships)} rule={req} />
      <DateField f={f} k={pre + 'dob'} label={t.dateOfBirth + ' *'} {...dob} rule={req} /><Field f={f} k={pre + 'mobile'} label={t.phone} prefix="+91" inputMode="tel" rule={mobile} />
      <SelectField f={f} k={pre + 'idType'} label={t.idDocument} options={opts(idTypes, t.idTypeName)} /><Field f={f} k={pre + 'last4'} label={t.idLast4} maxLength={4} autoCapitalize="characters" rule={(v) => !!v.trim() && id4(v)} />
    </Card>
  );
}
function FileRow({ f, k, title, hint, photo = false }: { f: FormState<any>; k: string; title: string; hint: string; photo?: boolean }) {
  const { s, t } = useTenant(), has = !!f.v[k], err = f.err[k];
  return (
    <Bind f={f} k={k} rule={(v) => !v && t.policeFilesNeeded}>
      <Tile lead={<Ic n={has ? 'check_circle' : photo ? 'add_a_photo_outlined' : 'upload_file'} color={has ? C.success : C.textSecondary} />} title={title} sub={<T s={13} c={err ? C.danger : C.textMuted}>{err ?? f.v[k + '_name'] ?? (has ? t.uploaded : hint)}</T>}
        trail={<Btn testID={'upload-' + k} kind="outlined" small label={has ? t.replace : t.upload} onPress={async () => { const r = await pickAndUpload(s.api, 'police', photo); if (r) f.set({ [k]: r.key, [k + '_name']: r.name }); }} />} />
    </Bind>
  );
}
