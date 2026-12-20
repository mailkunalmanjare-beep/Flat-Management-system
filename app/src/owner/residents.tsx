// Port of admin_web/lib/screens/residents_screen.dart: tenant invites (P2-ADM-01), lease requests (P2-ADM-02), KYC waiting for review (P2-ADM-03).
import React, { useState } from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { Btn, Card, Chip, EmptyState, T } from '../ui/base';
import { PillTabs } from '../ui/data';
import { Field, FormDialog, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { C, usePhone, type Tone } from '../ui/theme';
import { newPassword, onboardDialog } from './occupant_dialogs';
import { ExtrasTile, flatLabel, Frame, Load, Page, refreshCounts, Status, t, useOwner, write } from './ui';

const FLAT = 'flats(number, blocks(name), properties(name))';
export function ResidentsScreen() {
  const [tab, setTab] = useState(0);
  return <Frame title={t.navResidents}><Page><PillTabs labels={[t.tabInvites, t.tabLeaseRequests, t.tabDocReview]} selected={tab} onSelect={setTab} />{tab === 0 ? <Invites /> : tab === 1 ? <Requests /> : <KycReview />}</Page></Frame>;
}
/** ADR-034: invites don't expire; LOCKED = 15 minutes after every 5th wrong try. */
const stateOf = (i: Rec) => (i.revoked_at ? 'REVOKED' : i.locked_until && new Date(i.locked_until) > new Date() ? 'LOCKED' : i.accepted_at ? 'JOINED' : 'SENT');
const inviteTone = (s: string): Tone => (({ JOINED: 'success', SENT: 'primary', LOCKED: 'danger' }) as Record<string, Tone>)[s] ?? 'neutral';
const icon = (n: string, c = C.primary) => <Ic n={n} size={24} color={c} />;
const Item = (p: React.ComponentProps<typeof ExtrasTile>) => <Card pad={0} style={{ paddingHorizontal: 16, paddingVertical: 4 }}><ExtrasTile {...p} /></Card>;

function Invites() {
  const phone = usePhone(), q = useLoad(() => rows(db.from('resident_invites').select(`*, ${FLAT}, occupants(name)`).order('created_at', { ascending: false }).limit(300)), 'invites', { keep: true });
  return (
    <Load of={q}>
      {(list, reload) => (
        <>
          <View style={{ flexDirection: phone ? 'column' : 'row', alignItems: phone ? 'flex-start' : 'center', gap: phone ? 12 : 16 }}><View style={{ flex: phone ? undefined : 1 }}><T c={C.textMuted}>{t.inviteHelp}</T></View><Btn icon="person_add_alt" label={t.inviteTenant} onPress={() => void onboardDialog({ inviteTenant: true }).then((ok) => (ok ? reload() : undefined))} /></View>
          {!list.length && <EmptyState icon="mark_email_unread_outlined" message={t.noInvites} />}
          {list.map((i) => {
            const s = stateOf(i), family = i.relation === 'FAMILY';
            return <Item key={i.id} icon={icon(family ? 'family_restroom' : 'person_outline')} title={`${i.name} · ${flatLabel(i.flats)}`} sub={[family && t.familyOf(i.occupants?.name ?? ''), i.phone, `${t.sentCount(i.sent_count)} · ${fmtDate(i.created_at)}`].filter(Boolean).join('\n')}
              extras={<><Chip label={t.inviteState(s)} t={inviteTone(s)} />{s !== 'REVOKED' && <Btn testID={'newPassword' + i.id} kind="text" small icon="vpn_key" label={t.makePassword} onPress={() => newPassword(i)} />}{s !== 'REVOKED' && <Btn kind="text" small danger label={s === 'JOINED' ? t.removeAccess : t.revoke} onPress={async () => { if (await write(() => api.post(`/invites/${i.id}/revoke`, {}))) await reload(); }} />}</>} />;
          })}
        </>
      )}
    </Load>
  );
}
function Requests() {
  const q = useLoad(() => rows(db.from('lease_requests').select(`*, ${FLAT}, users!lease_requests_requested_by_fkey(name)`).order('status', { ascending: false }).order('created_at', { ascending: false }).limit(200)), 'leaseRequests', { keep: true });
  const decide = async (r: Rec, approve: boolean) => { if (await openDialog((close) => <Decide id={r.id} approve={approve} close={close} />)) { refreshCounts(); await q.reload(); } };
  return (
    <Load of={q}>
      {(list) => !list.length ? <EmptyState icon="inbox_outlined" message={t.noLeaseRequests} /> : (
        <>{list.map((r) => (
          <Item key={r.id} icon={icon(r.type === 'RENEW' ? 'autorenew' : 'logout')} title={`${flatLabel(r.flats)} · ${t.leaseRequestLine(r.type, fmtDate(r.requested_date))}`}
            extras={r.status !== 'PENDING' ? <Status s={r.status} tone={(s) => (s === 'APPROVED' ? 'success' : 'neutral')} /> : <><Btn kind="outlined" small icon="close" label={t.reject} onPress={() => void decide(r, false)} /><Btn small icon="check" label={t.approve} onPress={() => void decide(r, true)} /></>}
            sub={t.requestedBy(r.users?.name ?? '', fmtDate(r.created_at))} note={[r.note, r.decision_note && '→ ' + r.decision_note].filter(Boolean).join('\n')} />
        ))}</>
      )}
    </Load>
  );
}
function Decide({ id, approve, close }: { id: string; approve: boolean; close: (v?: any) => void }) {
  const f = useForm({ note: '' }), word = approve ? t.approve : t.reject;
  return <FormDialog title={word} saveLabel={word} danger={!approve} close={close} f={f} save={() => api.post(`/lease-requests/${id}/decide`, { approve, note: f.v.note.trim() })}><Field f={f} k="note" label={t.decisionNote} lines={3} /></FormDialog>;
}
/** ADR-036: a row opens the tenant's page to approve or reject. */
function KycReview() {
  const { nav } = useOwner(), q = useLoad(() => rows(db.from('occupants').select(`id, name, phone, profile_submitted_at, ${FLAT}`).eq('kyc_status', 'SUBMITTED').eq('status', 'ACTIVE').is('deleted_at', null).order('profile_submitted_at')), 'kycReview', { keep: true });
  return (
    <Load of={q}>
      {(list) => !list.length ? <EmptyState icon="task_alt" message={t.noDocsToReview} /> : (
        <>{list.map((o) => <Item key={o.id} icon={icon('verified_user_outlined', C.warning)} title={`${o.name} · ${flatLabel(o.flats)}`} sub={[o.phone, o.profile_submitted_at && fmtDate(o.profile_submitted_at)].filter(Boolean).join(' · ')} extras={icon('chevron_right', C.textMuted)} onPress={() => nav.push('/occupants/' + o.id)} />)}</>
      )}
    </Load>
  );
}
