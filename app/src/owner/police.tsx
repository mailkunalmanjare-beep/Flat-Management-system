// Port of admin_web/lib/screens/police_screen.dart (P1-ADM-12, ADR-043): the owner follows their tenants' police verification; the operator decides.
import React from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { Btn, Chip, Col, Detail, EmptyState, Row, T } from '../ui/base';
import { Table } from '../ui/data';
import { useLoad } from '../ui/loaded';
import { Dialog, openDialog } from '../ui/overlay';
import { productName, type Tone } from '../ui/theme';
import { downloadStored, flatLabel, Frame, Load, Page, refreshCounts, t } from './ui';

const SELECT = 'id, status, reject_reason, submitted_at, reviewed_at, certificate_key, owner_seen_at, details, occupants(name, phone), flats(number, blocks(name), properties(name))';
const tone = (s: string): Tone => (s === 'APPROVED' ? 'success' : s === 'REJECTED' ? 'danger' : 'warning');
const Status = ({ s }: { s: string }) => <Chip label={t.policeAppStatus(s)} t={tone(s)} />;
/** Clears a "New" badge; on failure it just stays until the next time. */
export async function markSeen(kind: 'police-verifications' | 'rent-agreements', x: Rec) {
  if (x.owner_seen_at) return;
  try { await api.post(`/${kind}/${x.id}/seen`, {}); } catch { /* next time */ }
  refreshCounts();
}
/** Saves a stored file under a readable name. */
export const downloadAs = (what: string, x: Rec, key: string) => downloadStored(key, `${what}-${x.occupants?.name ?? 'tenant'}.${key.split('.').pop()}`.replaceAll(' ', '-'));
async function download(v: Rec) { await downloadAs('police-verification', v, v.certificate_key); await markSeen('police-verifications', v); }

export function PoliceScreen() {
  const q = useLoad(() => rows(db.from('police_verifications').select(SELECT).order('submitted_at', { ascending: false })), 'police', { keep: true });
  return <Frame title={t.policeVerification} subtitle={t.policeOwnerSubtitle(productName)}><Load of={q}>{(list, reload) => (!list.length ? <EmptyState icon="local_police_outlined" message={t.noPoliceApplications} /> : <Page><PoliceTable list={list} onChanged={reload} /></Page>)}</Load></Frame>;
}
export function PoliceTable({ list, onChanged }: { list: Rec[]; onChanged: () => unknown }) {
  return (
    <Table phoneTitle={1} phoneTrailing={3} columns={[t.flat, t.tenant, t.mobile, t.status, t.submittedOn, t.certificate]} flex={[2, 2, 2, 3, 2, 3]} minWidth={960} onRow={(i) => void showDetails(list[i])}
      rows={list.map((v) => [flatLabel(v.flats), <T w={600}>{v.occupants?.name ?? '—'}</T>, v.occupants?.phone ?? '—', <View style={{ gap: 2 }}><Status s={v.status} />{v.reject_reason && <T s={12} max={2}>{v.reject_reason}</T>}</View>, fmtDate(v.submitted_at),
        v.certificate_key ? <Row wrap gap={6}><Btn kind="outlined" small icon="download" testID={'download-' + v.id} label={t.download} onPress={async () => { await download(v); await onChanged(); }} />{!v.owner_seen_at && <Chip label={t.newLabel} t="danger" />}</Row> : '—'])} />
  );
}
/** Read-only: what the tenant sent. */
function showDetails(v: Rec) {
  const d = v.details ?? {}, p = d.personal ?? {}, words = (a: unknown[], by: string) => a.filter(Boolean).join(by) || '—';
  const addr = (a?: Rec | null) => words(['houseNo', 'street', 'colony', 'city', 'tehsil', 'district', 'state', 'pincode'].map((k) => a?.[k]), ', ');
  const lines: [string, string][] = [
    [t.name, words([p.firstName, p.middleName, p.lastName], ' ')], [t.policeRelative, p.relativeName], [t.mobile, p.mobile], [t.dateOfBirth, fmtDate(p.dateOfBirth)], [t.occupation, p.occupation], [t.presentAddress, addr(d.present)], [t.previousAddress, addr(d.previous)],
    [t.permanentAddress, addr(d.permanent)], [t.familyMembers, words((d.family ?? []).map((f: Rec) => `${f.firstName} (${f.relationship})`), ', ')], [t.submittedOn, fmtDate(v.submitted_at)],
  ];
  return openDialog((close) => <Dialog title={`${t.policeVerification} · ${flatLabel(v.flats)}`} width={560} close={() => close()} actions={[{ label: t.close, kind: 'text', onPress: () => close() }]}><Col gap={6}><Row><Status s={v.status} /></Row>{v.reject_reason && <T>{t.reasonWas(v.reject_reason)}</T>}{lines.map(([k, x]) => <Detail key={k} k={k} v={x ?? '—'} />)}</Col></Dialog>);
}
/** On the tenant page: the latest application's status and the certificate. */
export function PoliceStatusLine({ occupantId }: { occupantId: string }) {
  const q = useLoad(() => rows(db.from('police_verifications').select(SELECT).eq('occupant_id', occupantId).order('submitted_at', { ascending: false }).limit(1)), 'policeLine:' + occupantId, { keep: true }), v = q.data?.[0];
  return (
    <Row wrap gap={10}>
      <T w={600}>{t.policeVerification}</T>{q.data && !v && <Chip label={t.policeNotApplied} t="neutral" />}
      {v && <><Status s={v.status} /><Btn kind="text" small label={t.viewDetails} onPress={() => void showDetails(v)} />{v.certificate_key && <Btn kind="outlined" small icon="download" label={t.downloadCertificate} onPress={() => download(v)} />}</>}
    </Row>
  );
}
