// Port of admin_web/lib/screens/agreement_screen.dart (P1-ADM-13, ADR-044): the owner starts rent agreements and follows them; the operator registers them.
import React from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { agreementTone, PartCard } from '../ui/agreement';
import { Btn, Chip, Col, EmptyState, Row, T } from '../ui/base';
import { Table } from '../ui/data';
import { useLoad } from '../ui/loaded';
import { Dialog, openDialog } from '../ui/overlay';
import { useNav } from '../ui/routes';
import { productName } from '../ui/theme';
import { downloadAs, markSeen } from './police';
import { ask, flatLabel, Frame, Load, openStored, Page, t, useOwner, write } from './ui';

const SELECT = 'id, flat_id, status, reject_reason, fix_by, agreement_key, owner_seen_at, sent_at, owner_part, tenant_part, occupants(name, phone), flats(number, blocks(name), properties(name))';
/** The owner may change a request until the tenant submits, or when the operator sent it back to the owner. */
export const agreementEditable = (status?: string, fixBy?: string | null) => status === 'WAITING_TENANT' || (status === 'REJECTED' && fixBy === 'OWNER');
async function download(a: Rec) { await downloadAs('rent-agreement', a, a.agreement_key); await markSeen('rent-agreements', a); }
const Status = ({ s }: { s: string }) => <Chip label={t.agr(s)} t={agreementTone(s)} />;

export function AgreementsScreen() {
  const { nav } = useOwner(), q = useLoad(() => rows(db.from('rent_agreements').select(SELECT).order('sent_at', { ascending: false })), 'agreements', { keep: true });
  return (
    <Frame title={t.rentAgreement} subtitle={t.rentAgreementSubtitle(productName)} actions={<><Btn kind="outlined" icon="badge_outlined" label={t.agrOwnerDetails} onPress={() => nav.push('/agreements/owner')} /><Btn icon="add" label={t.agrApply} onPress={() => nav.push('/agreements/apply')} /></>}>
      <Load of={q}>{(list, reload) => (!list.length ? <EmptyState icon="description_outlined" message={t.agrNone} /> : <Page><AgreementTable list={list} onChanged={reload} /></Page>)}</Load>
    </Frame>
  );
}
export function AgreementTable({ list, onChanged }: { list: Rec[]; onChanged: () => unknown }) {
  const nav = useNav(), go = (p: string) => nav.go(p);
  return (
    <Table phoneTitle={1} phoneTrailing={3} columns={[t.flat, t.tenant, t.mobile, t.status, t.agrSentOn, t.rentAgreement]} flex={[2, 2, 2, 3, 2, 3]} minWidth={960} onRow={(i) => void showAgreement(list[i], go).then(onChanged)}
      rows={list.map((a) => [flatLabel(a.flats), <T w={600}>{a.occupants?.name ?? '—'}</T>, a.occupants?.phone ?? '—', <Row wrap gap={6}><Status s={a.status} />{!a.owner_seen_at && <Chip label={t.newLabel} t="danger" />}</Row>, fmtDate(a.sent_at),
        a.status === 'REGISTERED' && a.agreement_key ? <Btn kind="outlined" small icon="download" testID={'download-' + a.id} label={t.download} onPress={async () => { await download(a); await onChanged(); }} /> : '—'])} />
  );
}
/** Both parts with their documents (the owner may open the tenant's), and what the owner can do now. */
async function showAgreement(a: Rec, go: (path: string) => void) {
  const own = a.owner_part ?? {}, ten = a.tenant_part, seen = markSeen('rent-agreements', a);
  await openDialog((close) => {
    const part = (title: string, p?: Rec | null, open = true) => <PartCard title={title} part={p} l={t.agr} onOpen={open ? openStored : undefined} />;
    const cancel = async () => { if ((await ask(t.agrCancelConfirm, t.agrCancel)) && (await write(() => api.post(`/rent-agreements/${a.id}/cancel`, {})))) close(); };
    return (
      <Dialog title={`${t.rentAgreement} · ${flatLabel(a.flats)}`} width={640} close={() => close()} actions={[
        ...(a.status === 'WAITING_TENANT' ? [{ label: t.agrCancel, kind: 'text' as const, danger: true, testID: 'cancelAgreement', onPress: cancel }] : []), { label: t.close, kind: 'text', onPress: () => close() },
        ...(agreementEditable(a.status, a.fix_by) ? [{ label: a.status === 'REJECTED' ? t.agrResubmit : t.edit, kind: 'outlined' as const, testID: 'editAgreement', onPress: () => { close(); go('/agreements/apply?flat=' + a.flat_id); } }] : []),
        ...(a.status === 'REGISTERED' && a.agreement_key ? [{ label: t.agrDownload, icon: 'download', onPress: () => download(a) }] : []),
      ]}>
        <Col gap={12}>
          <Row><Status s={a.status} /></Row>
          {a.status === 'REJECTED' && <View><T>{t.reasonWas(a.reject_reason ?? '')}</T><T w={600}>{a.fix_by === 'OWNER' ? t.agrFixOwner : t.agrFixTenant}</T></View>}
          {part(t.agr('terms'), own.terms, false)}{ten ? <>{part(t.agr('tenantPart'), ten.tenant)}{part(t.agr('witness2'), ten.witness)}</> : <T>{t.agrTenantPending}</T>}
          {part(t.agr('owner'), own.owner)}{part(t.agr('witness1'), own.witness)}{part(t.agrDocs, own.property)}
        </Col>
      </Dialog>
    );
  });
  await seen; // so the list reloads without the "New" badge
}
/** On the tenant page: the latest agreement's status. */
export function AgreementStatusLine({ occupantId }: { occupantId: string }) {
  const nav = useNav(), q = useLoad(() => rows(db.from('rent_agreements').select(SELECT).eq('occupant_id', occupantId).neq('status', 'CANCELLED').order('sent_at', { ascending: false }).limit(1)), 'agreementLine:' + occupantId, { keep: true }), a = q.data?.[0];
  return (
    <Row wrap gap={10}>
      <T w={600}>{t.rentAgreement}</T>{q.data && !a && <Chip label={t.agrNotStarted} t="neutral" />}
      {/* inside a dialog there is no page to go to: the details open only on the tenant's page */}
      {a && <><Status s={a.status} />{nav && <Btn kind="text" small label={t.viewDetails} onPress={() => void showAgreement(a, (p) => nav.go(p)).then(() => q.reload()).catch(() => {})} />}</>}
    </Row>
  );
}
