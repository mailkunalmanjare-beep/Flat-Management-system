// Ports of ops_web/lib/screens/{police,agreement}_screens.dart (P1-OPS-10, P1-OPS-11; ADR-043, ADR-044): the operator decides what tenants sent.
import React, { useState } from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { mimeOf, openUrl, pickFile } from '../device';
import { agreementTone, PartCard } from '../ui/agreement';
import { Btn, Card, Chip, ChoiceChip, Detail, EmptyState, H2, Row, T } from '../ui/base';
import { Table } from '../ui/data';
import { Bind, Field, FormDialog, useForm } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { act, confirm, openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, type Tone } from '../ui/theme';
import { askReason, Frame, joined, Load, Page, required, t, useOps, waiting } from './ui';

const policeTone = (s: string): Tone => (s === 'APPROVED' ? 'success' : s === 'REJECTED' ? 'danger' : 'warning');
/** Waiting ones first; a row opens the request. */
function RequestList({ path, title, subtitle, icon, empty, states, label, tone, columns, cells }: { path: 'police-verifications' | 'rent-agreements'; title: string; subtitle: string; icon: string; empty: string; states: string[]; label: (s: string) => string; tone: (s: string) => Tone; columns: string[]; cells: (x: Rec) => React.ReactNode[] }) {
  const { nav } = useOps(), [status, setStatus] = useState<string | null>('SUBMITTED'), q = useLoad(() => api.getList('/ops/' + path, { status }), `${path}:${status}`, { keep: true });
  return (
    <Frame title={title} subtitle={subtitle}>
      <Page>
        <Row wrap gap={8}>{[null, ...states].map((s) => <ChoiceChip key={s ?? ''} label={s ? label(s) : t.all} on={status === s} onPress={() => setStatus(s)} />)}</Row>
        <Load of={q}>
          {(list) => !list.length ? <EmptyState icon={icon} message={empty} /> : <Table columns={[...columns, t.status, t.submitted]} minWidth={900} phoneTitle={path === 'rent-agreements' ? 3 : 2} phoneTrailing={4} onRow={(i) => nav.push(`${path === 'rent-agreements' ? '/agreements' : '/police'}/${list[i].id}`)} rows={list.map((x) => [...cells(x), <Chip label={label(x.status)} t={tone(x.status)} />, fmtDate(x.submittedAt)])} />}
        </Load>
      </Page>
    </Frame>
  );
}
export const PoliceListScreen = () => <RequestList path="police-verifications" title={t.navPolice} subtitle={t.policeOpsSubtitle} icon="local_police_outlined" empty={t.noPolice} states={['SUBMITTED', 'APPROVED', 'REJECTED']} label={t.policeStatus} tone={policeTone} columns={[t.organization, t.flat, t.resident, t.mobile]} cells={(v) => [v.orgName, v.flat ?? '', <T w={600}>{v.residentName ?? ''}</T>, v.phone ?? '—']} />;
export const AgreementListScreen = () => <RequestList path="rent-agreements" title={t.navAgreements} subtitle={t.agreementsOpsSubtitle} icon="description_outlined" empty={t.noAgreements} states={['SUBMITTED', 'IN_PROCESS', 'REGISTERED', 'REJECTED']} label={t.agr} tone={agreementTone} columns={[t.organization, t.flat, t.owner, t.resident]} cells={(a) => [a.orgName, a.flat ?? '', a.ownerName ?? '—', <T w={600}>{a.tenantName ?? ''}</T>]} />;

const openFile = (path: string, key: string) => act(async () => openUrl((await api.get(path + '/file', { key })).url));
/** Picks the result (certificate or registered agreement), asks, uploads it, then records the decision. */
async function finish(path: string, title: string, body: (file: string) => string, urlPath: string, decide: string, field: string) {
  let f: Awaited<ReturnType<typeof pickFile>> = null;
  await act(async () => { f = await pickFile('.pdf,.jpg,.jpeg,.png'); });
  const file = f as { name: string; bytes: Uint8Array } | null;
  if (!file || !(await confirm({ title, body: body(file.name), ok: title, cancel: t.cancel }))) return false;
  const type = /\.(pdf|png)$/i.test(file.name) ? mimeOf(file.name) : 'image/jpeg';
  return act(async () => { const u = await api.post(`${path}/${urlPath}`, { contentType: type, size: file.bytes.length }); await api.putToStorage(u.url, file.bytes, type); await api.post(`${path}/${decide}`, { [field]: u.key }); });
}
/** After a decision: the page and the menu badges. */
const after = (reload: () => Promise<void>) => async (p: Promise<unknown>) => { if (await p) { void waiting.load(true); await reload(); } };

/** One application laid out like the police portal, to copy into it; approve with the certificate or reject. */
export function PoliceDetailScreen() {
  const { id } = usePage(), path = '/ops/police-verifications/' + id, q = useLoad(() => api.get(path), path, { keep: true });
  return (
    <Frame title={t.navPolice} back={[t.allApplications, '/police']}>
      <Load of={q}>
        {(r, reload) => {
          const a: Rec = r.application, d: Rec = a.details, p: Rec = d.personal, done = after(reload), family: Rec[] = d.family ?? [];
          const file = (icon: string, label: string, key: string) => <Btn kind="outlined" icon={icon} label={label} onPress={() => void openFile(path, key)} />;
          return (
            <Page>
              <Card pad={16}>
                <Row wrap style={{ columnGap: 16, rowGap: 12 }}>
                  <View><H2>{`${r.residentName} · ${r.flat}`}</H2><T c={C.textMuted}>{`${r.orgName} · ${t.submittedOn(fmtDate(a.submittedAt))}`}</T></View><Chip label={t.policeStatus(a.status)} t={policeTone(a.status)} />{a.rejectReason && <T>{t.reasonWas(a.rejectReason)}</T>}
                  {file('photo_outlined', t.tenantPhoto, a.photoKey)}{file('badge_outlined', t.idScan, a.idDocKey)}{a.certificateKey && file('verified_outlined', t.certificate, a.certificateKey)}
                  {a.status === 'SUBMITTED' && (
                    <>
                      <Btn testID="approvePolice" icon="upload_file" label={t.approveUpload} onPress={() => void done(finish(path, t.approvePolice, t.approvePoliceBody, 'certificate-url', 'approve', 'certificateKey'))} />
                      <Btn testID="rejectPolice" kind="text" danger label={t.rejectPolice} onPress={() => void done(askReason({ title: t.rejectPolice, body: t.rejectPoliceBody, send: (reason) => api.post(path + '/reject', { reason }) }))} />
                    </>
                  )}
                </Row>
              </Card>
              <Part title={t.ownerInformation} rows={[...(r.owners ?? []).map((o: Rec) => [t.owner, joined(o.name, o.phone, o.email)]), [t.rentedPremises, `${r.flat} — ${r.propertyAddress}`]]} />
              <Part title={t.personalInformation} rows={[
                [t.firstName, p.firstName], [t.middleName, p.middleName], [t.lastName, p.lastName], [t.relationType, `${t.relation(p.relationType)} ${p.relativeName}`], [t.mobile, p.mobile], [t.purpose, p.purpose], [t.occupation, p.occupation], [t.gender, p.gender],
                [t.dateOfBirth, fmtDate(p.dateOfBirth)], [t.idDocument, `${d.idType} ·· ${d.idLast4} ${t.fullNumberOnScan}`],
              ]} />
              <Part title={t.presentAddress} rows={address(d.present)} />{d.previous && <Part title={t.previousAddress} rows={address(d.previous)} />}<Part title={t.permanentAddress} rows={address(d.permanent)} />
              <Part title={t.familyMembers} rows={family.length ? family.map((m) => [m.relationship, joined([m.firstName, m.middleName, m.lastName].filter(Boolean).join(' '), fmtDate(m.dateOfBirth), m.mobile, m.idType && `${m.idType} ·· ${m.idLast4 ?? ''}`)]) : [[t.familyMembers, t.none]]} />
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
type Line = [string, unknown];
const Part = ({ title, rows }: { title: string; rows: Line[] }) => <Card pad={16} gap={4}><H2>{title}</H2>{rows.map(([k, v], i) => <Detail key={i} k={k} kw={200} v={<T sel>{v == null || v === '' ? '—' : String(v)}</T>} />)}</Card>;
const address = (x: Rec | null = {}): Line[] => [
  [t.houseNo, x?.houseNo], [t.streetName, x?.street], [t.colony, x?.colony], [t.cityTown, x?.city], [t.tehsil, x?.tehsil], [t.country, 'India'], [t.stateName, x?.state], [t.district, x?.district], [t.policeStation, x?.policeStation], [t.pincode, x?.pincode],
  ...(x?.from || x?.to ? ([[t.dateOfOccupancy, fmtDate(x.from)], [t.dateOfLeaving, fmtDate(x.to)]] as Line[]) : []),
];

/** One agreement laid out to copy into the state portal; register it with the signed copy, or send it back. */
export function AgreementDetailScreen() {
  const { id } = usePage(), path = '/ops/rent-agreements/' + id, q = useLoad(() => api.get(path), path, { keep: true });
  return (
    <Frame title={t.navAgreements} back={[t.allAgreements, '/agreements']}>
      <Load of={q}>
        {(r, reload) => {
          const a: Rec = r.agreement, own: Rec = a.ownerPart, ten: Rec = a.tenantPart ?? {}, done = after(reload), open = (key: string) => void openFile(path, key), todo = a.status === 'SUBMITTED' || a.status === 'IN_PROCESS';
          const part = (title: string, p?: Rec | null, extra?: [string, string][]) => <PartCard title={title} part={p} l={t.agr} onOpen={open} extra={extra} />;
          return (
            <Page>
              <Card pad={16}>
                <Row wrap style={{ columnGap: 16, rowGap: 12 }}>
                  <View><H2>{`${r.tenantName} · ${r.flat}`}</H2><T c={C.textMuted}>{`${r.orgName} · ${t.submittedOn(fmtDate(a.submittedAt))}`}</T></View><Chip label={t.agr(a.status)} t={agreementTone(a.status)} />
                  {a.status === 'REJECTED' && <><T>{t.reasonWas(a.rejectReason ?? '')}</T><T>{t.waitingForFix(a.fixBy === 'OWNER' ? t.fixOwner : t.fixTenant)}</T></>}
                  {a.agreementKey && <Btn kind="outlined" icon="verified_outlined" label={t.registeredAgreement} onPress={() => open(a.agreementKey)} />}
                  {a.status === 'SUBMITTED' && <Btn testID="inProcess" kind="outlined" label={t.markInProcess} onPress={() => done(act(() => api.post(path + '/in-process')))} />}
                  {todo && (
                    <>
                      <Btn testID="registerAgreement" icon="upload_file" label={t.registerAgreement} onPress={() => void done(finish(path, t.registerAgreement, t.registerAgreementBody, 'agreement-url', 'register', 'agreementKey'))} />
                      <Btn testID="rejectAgreement" kind="text" danger label={t.rejectAgreement} onPress={() => void done(openDialog((close) => <RejectAgreement path={path} close={close} />))} />
                    </>
                  )}
                </Row>
              </Card>
              {part(t.agr('property'), own.property, [[t.agr('flat'), `${r.flat} — ${r.propertyAddress}`], ...(r.areaSqft != null ? [[t.agr('area'), String(r.areaSqft)] as [string, string]] : [])])}{part(t.agr('terms'), own.terms)}
              {part(t.agr('owner'), own.owner, (r.owners ?? []).map((o: Rec) => [t.ownerLogin, joined(o.name, o.phone, o.email)]))}{part(t.agr('tenantPart'), ten.tenant, [[t.tenantContact, joined(r.tenantName, r.tenantPhone)]])}{part(t.agr('witness1'), own.witness)}{part(t.agr('witness2'), ten.witness)}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
/** A rejection needs a reason and who must fix it. */
function RejectAgreement({ path, close }: { path: string; close: (v?: any) => void }) {
  const f = useForm({ fixBy: null as string | null, reason: '' });
  return (
    <FormDialog title={t.rejectAgreement} saveLabel={t.rejectAgreement} danger close={close} f={f} save={() => api.post(path + '/reject', { reason: f.v.reason.trim(), fixBy: f.v.fixBy })}>
      <T>{t.rejectAgreementBody}</T><T w={600}>{t.whoFixes}</T>
      <Bind f={f} k="fixBy" rule={required}><Row gap={8}>{([['OWNER', t.fixOwner], ['TENANT', t.fixTenant]] as const).map(([v, label]) => <ChoiceChip key={v} testID={'fix-' + v} label={label} on={f.v.fixBy === v} onPress={() => f.set({ fixBy: v })} />)}</Row>{f.err.fixBy && <T s={12} c={C.danger}>{f.err.fixBy}</T>}</Bind>
      <Field f={f} k="reason" label={t.reason} lines={2} maxLength={300} rule={required} />
    </FormDialog>
  );
}
