// Ports of ops_web/lib/screens/{dashboard,organizations,owner_invites,plans_jobs,users,announcements}_screen(s).dart (P1-OPS-01..09).
import * as Clipboard from 'expo-clipboard';
import React, { useState } from 'react';
import { View } from 'react-native';
import { config } from '../core/config';
import { addDays, fmtDate, fmtDateTime, fmtPeriod, indianMobile, inr, isoDate, num, toDate, today } from '../core/format';
import type { Rec } from '../core/money';
import { Rules } from '../core/rules';
import { api } from '../core/session';
import { Btn, Card, CardHeader, Chip, Col, EmptyState, IconBtn, Initials, Row, T, Tile } from '../ui/base';
import { Kpi, KpiGrid, MonthBars, Table } from '../ui/data';
import { DateField, Field, FormDialog, Input, Select, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { act, openDialog, toast } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, usePhone } from '../ui/theme';
import { askReason, Frame, joined, Load, OrgStatus, Page, planOptions, PLANS, required, t, useOps } from './ui';

type Close = (v?: any) => void;
const write = (f: () => Promise<unknown>) => act(f);
const Box = ({ w, children }: { w: number; children: React.ReactNode }) => <View style={usePhone() ? { width: '100%' } : { width: w, maxWidth: '100%' }}>{children}</View>;
const start = { alignSelf: 'flex-start' } as const;

/** P1-OPS-05: the platform at a glance (counts and totals only). */
export function DashboardScreen() {
  const { nav } = useOps(), q = useLoad(() => api.get('/ops/dashboard'), 'dashboard', { keep: true });
  return (
    <Frame title={t.navDashboard}>
      <Load of={q}>
        {(d) => {
          const months: Rec[] = d.newOrganizations ?? [], expiring: Rec[] = d.expiringSoon ?? [], failed = d.failedJobs ?? 0;
          return (
            <Page>
              <KpiGrid>
                <Kpi hero label={t.kpiOrganizations} value={String(d.organizations)} caption={Object.entries(d.byPlan ?? {}).map(([k, v]) => `${k} ${v}`).join(' · ')} tag={d.suspended ? t.suspendedCount(d.suspended) : null} tagTone="danger" onPress={() => nav.go('/organizations')} />
                <Kpi label={t.kpiFlats} value={String(d.flats)} /><Kpi label={t.kpiTenants} value={String(d.tenants)} caption={t.residentLogins(d.residentLogins)} /><Kpi positive label={t.kpiCollected} value={inr(d.collectedThisMonth)} caption={t.collectedCaption} />
              </KpiGrid>
              <Card gap={12}><CardHeader title={t.newOrganizations} /><MonthBars labels={months.map((m) => fmtPeriod(m.month).split(' ')[0])} values={months.map((m) => num(m.count))} format={(v) => v.toFixed(0)} height={180} /></Card>
              <Row wrap top gap={16}>
                <Box w={520}><Card><CardHeader title={t.expiringSoon} />{!expiring.length && <T style={{ marginTop: 8 }}>{t.noneExpiring}</T>}{expiring.map((o) => <Tile key={o.id} title={o.name} sub={`${o.planCode} · ${t.endsOn(fmtDate(o.planValidTill))}`} trail={<Ic n="chevron_right" />} onPress={() => nav.go('/organizations/' + o.id)} />)}</Card></Box>
                <Box w={320}><Kpi label={t.navJobs} value={failed < 0 ? '—' : String(failed)} danger={failed > 0} caption={failed === 0 ? t.allJobsOk : t.failedJobsCaption} onPress={() => nav.go('/jobs')} /></Box>
              </Row>
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}

/** P1-OPS-01: every organization, searchable by name or owner email / phone; filters by plan and status. */
export function OrganizationsScreen() {
  const { nav } = useOps(), [text, setText] = useState(''), [find, setFind] = useState(''), [plan, setPlan] = useState<string | null>(null), [status, setStatus] = useState<string | null>(null);
  const q = useLoad(() => api.getList('/ops/organizations', { q: find, plan, status }), `organizations:${find}:${plan}:${status}`, { keep: true });
  return (
    <Frame title={t.navOrganizations}>
      <Page>
        <Row wrap gap={12}>
          <Box w={320}><Input value={text} onChange={setText} placeholder={t.searchOrganizations} enter={() => setFind(text.trim())} /></Box>
          <Box w={180}><Select value={plan} onChange={setPlan} options={[{ value: null, label: t.allPlans }, ...PLANS.map((p) => ({ value: p, label: p }))]} /></Box>
          <Box w={180}><Select value={status} onChange={setStatus} options={[{ value: null, label: t.allStatuses }, { value: 'ACTIVE', label: t.active }, { value: 'SUSPENDED', label: t.suspended }]} /></Box>
        </Row>
        <Load of={q}>
          {(list) => !list.length ? <EmptyState icon="search_off" message={t.noOrganizations} /> : (
            <Table columns={[t.organization, t.owner, t.plan, t.validTill, t.kpiFlats, t.lastActivity, t.status]} numeric={[4]} flex={[3, 3, 2, 2, 1, 3, 2]} minWidth={960} phoneTrailing={6} onRow={(i) => nav.push('/organizations/' + list[i].id)}
              rows={list.map((o) => [<T w={600}>{o.name}</T>, <T s={12}>{[o.ownerEmail, o.ownerPhone].filter(Boolean).join('\n')}</T>, o.planCode, fmtDate(o.planValidTill), String(o.flats), fmtDateTime(o.lastActivity), <OrgStatus s={o.status} />])} />
          )}
        </Load>
      </Page>
    </Frame>
  );
}
/** "lease update", "Operator: SUSPEND": never the values. */
const activityLabel = (a: Rec) => (a.op ? t.operatorAction(a.op) : t.entityAction(a.entity.replaceAll('_', ' '), a.action.toLowerCase()));
/** P1-OPS-06: one organization: contacts, plan, usage vs limits, who did what. No tenant data. */
export function OrganizationScreen() {
  const { id } = usePage(), q = useLoad(async () => { const [o, activity, plans] = await Promise.all([api.get('/ops/organizations/' + id), api.getList(`/ops/organizations/${id}/activity`), api.getList('/ops/plans')]); return { o, activity, plans }; }, 'organization:' + id, { keep: true });
  return <Frame title={t.organization} back={[t.allOrganizations, '/organizations']}><Load of={q}>{(d, reload) => <Organization {...d} reload={reload} />}</Load></Frame>;
}
function Organization({ o, activity, plans, reload }: { o: Rec; activity: Rec[]; plans: Rec[]; reload: () => Promise<void> }) {
  const on = o.status === 'ACTIVE', of = (used: unknown, max: unknown) => (max == null ? String(used) : `${used} / ${max}`);
  const status = async () => { if (await askReason({ title: on ? t.suspend : t.reactivate, body: on ? t.suspendBody(o.name) : t.reactivateBody(o.name), danger: on, send: (reason) => api.put(`/ops/organizations/${o.id}/status`, { status: on ? 'SUSPENDED' : 'ACTIVE', reason }) })) await reload(); };
  const plan = async () => { if (await openDialog((close) => <ChangePlan o={o} plans={plans} close={close} />)) await reload(); };
  return (
    <Page>
      <Card>
        <Row wrap style={{ columnGap: 24, rowGap: 12 }}>
          <View><T s={24} w={600} h>{o.name}</T><T c={C.textMuted}>{t.since(fmtDate(o.createdAt))}</T></View><OrgStatus s={o.status} />{o.statusReason && <T c={C.textMuted}>{t.reasonWas(o.statusReason)}</T>}
          <T>{`${o.planCode} · ${o.planValidTill ? t.validTillDate(fmtDate(o.planValidTill)) : t.noEndDate}`}</T>
          <Btn testID="changePlan" kind="outlined" icon="edit_outlined" label={t.changePlan} onPress={() => void plan()} /><Btn testID="orgStatus" danger={on} icon={on ? 'block' : 'check_circle_outline'} label={on ? t.suspend : t.reactivate} onPress={() => void status()} />
        </Row>
      </Card>
      <KpiGrid>
        <Kpi label={t.kpiFlats} value={of(o.flats, o.maxFlats)} danger={o.maxFlats != null && o.flats > o.maxFlats} caption={t.propertiesCount(o.properties)} /><Kpi label={t.kpiTenants} value={String(o.tenants)} caption={t.residentLogins(o.residentLogins)} />
        <Kpi label={t.messagesThisMonth} value={of(o.messagesThisMonth, o.monthlyMessages)} /><Kpi label={t.lastActivity} value={o.lastActivity ? fmtDate(o.lastActivity) : '—'} />
      </KpiGrid>
      <Card><CardHeader title={t.ownerAndStaff} />{(o.admins ?? []).map((a: Rec) => <Tile key={a.id} lead={<Initials name={a.name ?? '?'} />} title={`${a.name} · ${a.role === 'OWNER_ADMIN' ? t.owner : t.staff}`} sub={<T s={13} c={C.textMuted} sel>{joined(a.email, a.phone)}</T>} trail={a.active ? null : <Chip label={t.disabled} t="danger" />} />)}</Card>
      <CardHeader title={t.recentActivity} />
      {!activity.length ? <EmptyState icon="history" message={t.noActivity} /> : <Table columns={[t.when, t.who, t.what]} flex={[2, 2, 4]} minWidth={560} phoneTitle={2} rows={activity.map((a) => [fmtDateTime(a.at), a.who ?? '', activityLabel(a)])} />}
    </Page>
  );
}
const ValidTill = ({ f }: { f: ReturnType<typeof useForm<any>> }) => f.v.plan !== 'FREE' && <DateField f={f} k="till" label={t.pickValidTill} first={today()} last={addDays(today(), 1826)} start={addDays(today(), 30)} clear />;
function ChangePlan({ o, plans, close }: { o: Rec; plans: Rec[]; close: Close }) {
  const f = useForm<Rec>({ plan: o.planCode, till: o.planValidTill ?? null });
  return <FormDialog title={t.changePlan} saveLabel={t.save} close={close} f={f} save={() => api.put(`/ops/organizations/${o.id}/plan`, { planCode: f.v.plan, validTill: f.v.till })}><SelectField f={f} k="plan" label={t.plan} options={planOptions(plans)} /><ValidTill f={f} /></FormDialog>;
}

/** What the operator sends on WhatsApp / SMS when there is no email, or it went to spam. */
export const inviteMessage = (i: Rec) => t.ownerInviteMessage(i.name, config.adminSiteUrl, [i.email, i.phone].filter(Boolean).join(' / '));
const inviteSent = (r: Rec) => toast(r.emailSent ? t.inviteEmailSent : (r.emailError ?? t.inviteEmailFailed));
/** P1-OPS-09: an invite starts an owner on the chosen plan (sign-up itself is open, ADR-047). */
export function OwnerInvitesScreen() {
  const { nav } = useOps(), q = useLoad(async () => { const [list, plans] = await Promise.all([api.getList('/ops/owner-invites'), api.getList('/ops/plans')]); return { list, plans }; }, 'ownerInvites', { keep: true });
  return (
    <Frame title={t.navOwnerInvites} subtitle={t.ownerInvitesSubtitle}>
      <Load of={q}>
        {({ list, plans }, reload) => (
          <Page gap={10}>
            <Btn testID="newOwnerInvite" icon="person_add_alt" label={t.newOwnerInvite} style={start} onPress={() => void openDialog<Rec>((close) => <InviteDialog plans={plans} close={close} />).then((r) => { if (r) { inviteSent(r); void reload(); } })} />
            {!list.length && <EmptyState icon="mail_outline" message={t.noOwnerInvites} />}
            {list.map((i) => (
              <Card key={i.id} pad={16}>
                <Row wrap style={{ columnGap: 12, rowGap: 8 }}>
                  <Box w={380}><T w={600}>{i.name}</T><T sel>{joined(i.email, i.phone)}</T><T s={12} c={C.textMuted}>{joined(i.planCode, i.validTill && t.validTillDate(fmtDate(i.validTill)), t.invitedOn(fmtDate(i.createdAt)), i.emailSentAt && t.emailSent)}</T></Box>
                  {i.status === 'ACCEPTED' ? <Chip label={t.inviteAccepted} t="success" /> : i.status === 'REVOKED' ? <Chip label={t.inviteRevoked} t="neutral" /> : <Chip label={t.invitePending} t="warning" />}
                  {i.status === 'ACCEPTED' && i.orgId && <Btn kind="text" small label={i.orgName ?? t.organization} onPress={() => nav.push('/organizations/' + i.orgId)} />}
                  {i.status === 'PENDING' && (
                    <>
                      <Btn kind="text" small icon="copy" label={t.copyMessage} onPress={async () => { await Clipboard.setStringAsync(inviteMessage(i)); toast(t.copied); }} />
                      {i.email && <Btn kind="text" small label={t.resendEmail} onPress={async () => { inviteSent(await api.post(`/ops/owner-invites/${i.id}/resend`)); await reload(); }} />}
                      <Btn kind="text" small danger label={t.revokeInvite} onPress={() => void askReason({ title: t.revokeInvite, body: t.revokeInviteBody(i.name), send: (reason) => api.post(`/ops/owner-invites/${i.id}/revoke`, { reason }) }).then((ok) => (ok ? reload() : undefined))} />
                    </>
                  )}
                </Row>
              </Card>
            ))}
          </Page>
        )}
      </Load>
    </Frame>
  );
}
/** Name, email and/or mobile, plan and its end date. */
export function InviteDialog({ plans, close }: { plans: Rec[]; close: Close }) {
  const f = useForm<Rec>({ inviteName: '', inviteEmail: '', invitePhone: '', plan: 'FREE', till: null });
  const contact = (check: (s: string) => string | false) => (v: string) => (v.trim() ? check(v.trim()) : !f.v.inviteEmail.trim() && !f.v.invitePhone.trim() && t.emailOrMobile);
  const save = () => { const v = f.v; return api.post('/ops/owner-invites', { name: v.inviteName.trim(), email: v.inviteEmail.trim().toLowerCase() || null, phone: v.invitePhone.trim() ? indianMobile(v.invitePhone) : null, planCode: v.plan, validTill: v.plan === 'FREE' ? null : v.till }); };
  return (
    <FormDialog title={t.newOwnerInvite} saveLabel={t.sendInvite} close={close} f={f} save={save}>
      <Field f={f} k="inviteName" label={t.ownerName} rule={required} /><Field f={f} k="inviteEmail" label={t.email} inputMode="email" autoCapitalize="none" rule={contact((s) => !Rules.email(s) && t.invalidEmail)} />
      <Field f={f} k="invitePhone" label={t.mobile} prefix="+91" inputMode="tel" rule={contact((s) => !indianMobile(s) && t.invalidMobile)} /><SelectField f={f} k="plan" label={t.plan} options={planOptions(plans)} /><ValidTill f={f} />
    </FormDialog>
  );
}

/** P1-OPS-03: plans, prices, limits and features. */
export function PlansScreen() {
  const q = useLoad(() => api.getList('/ops/plans'), 'plans', { keep: true });
  return (
    <Frame title={t.navPlans}>
      <Load of={q}>
        {(list, reload) => (
          <Page gap={10}>
            {list.map((p) => (
              <Card key={p.code} pad={16}><Row gap={8}><Col flex><T w={600}>{`${p.name} (${p.code})`}</T><T>{t.planCaption(inr(p.pricePerFlat), p.maxFlats ?? t.unlimited, p.monthlyMessages)}</T><T s={12} c={C.textMuted}>{p.features.join(', ')}</T></Col>
                <IconBtn n="edit_outlined" label={`${t.edit} ${p.code}`} onPress={() => void openDialog((close) => <PlanDialog p={p} close={close} />).then((ok) => (ok ? reload() : undefined))} /></Row></Card>
            ))}
          </Page>
        )}
      </Load>
    </Frame>
  );
}
function PlanDialog({ p, close }: { p: Rec; close: Close }) {
  const f = useForm<Rec>({ name: p.name, price: String(p.pricePerFlat), maxFlats: String(p.maxFlats ?? ''), messages: String(p.monthlyMessages), features: p.features.join(', ') });
  const whole = (empty: boolean) => (v: string) => !(empty && !v.trim()) && !/^\d+$/.test(v.trim()) && t.invalidNumber;
  const save = () => { const v = f.v; return api.put('/ops/plans/' + p.code, { name: v.name.trim(), pricePerFlat: v.price.trim(), maxFlats: v.maxFlats.trim() ? +v.maxFlats : null, monthlyMessages: +v.messages, features: v.features.split(',').map((x: string) => x.trim().toUpperCase()).filter(Boolean) }); };
  return (
    <FormDialog title={`${t.edit} ${p.code}`} saveLabel={t.save} close={close} f={f} save={save}>
      <Field f={f} k="name" icon="category_outlined" label={t.planName} rule={required} /><Field f={f} k="price" label={t.pricePerFlat} inputMode="decimal" rule={(v) => !/^\d+(\.\d+)?$/.test(v.trim()) && t.invalidNumber} /><Field f={f} k="maxFlats" label={t.maxFlatsBlank} inputMode="numeric" rule={whole(true)} />
      <Field f={f} k="messages" label={t.monthlyMessages} inputMode="numeric" rule={whole(false)} /><Field f={f} k="features" label={t.features} />
    </FormDialog>
  );
}
/** P1-OPS-04: failed background jobs and retry. */
export function JobsScreen() {
  const q = useLoad(() => api.getList('/ops/jobs'), 'jobs', { keep: true });
  return (
    <Frame title={t.navJobs}>
      <Load of={q}>
        {(jobs, reload) => (
          <Page>{!jobs.length ? <EmptyState icon="check_circle_outline" message={t.allJobsOk} /> : (
            <Table columns={[t.when, t.queue, t.type, t.error, '']} flex={[2, 2, 2, 4, 1]} phoneTitle={2} phoneTrailing={4} rows={jobs.map((j) => [fmtDateTime(j.enqueuedAt), j.queue, String(j.message.type), <T max={2}>{String(j.message.error)}</T>, <Btn kind="text" small label={t.retry} onPress={async () => { await api.post(`/ops/jobs/${j.queue}/${j.id}/retry`); await reload(); }} />])} />
          )}</Page>
        )}
      </Load>
    </Frame>
  );
}

/** P1-OPS-07: find an account by mobile (any) or name / email (owners, staff); disable, enable or remove a resident. */
export function UsersScreen() {
  const [text, setText] = useState(''), [find, setFind] = useState(''), search = () => { if (text.trim().length >= 3) setFind(text.trim()); };
  const q = useLoad(async () => (find ? api.getList('/ops/users', { q: find }) : null), 'users:' + find, { keep: true });
  return (
    <Frame title={t.navUsers} subtitle={t.usersSubtitle}>
      <Page>
        <Row wrap gap={12}><Box w={380}><Input testID="userSearch" value={text} onChange={setText} placeholder={t.searchUsers} autoCapitalize="none" enter={search} /></Box><Btn label={t.search} onPress={search} /></Row>
        <Load of={q}>{(list, reload) => list && (!list.length ? <EmptyState icon="person_search" message={t.noUsers} /> : <Col gap={10}>{list.map((u) => <UserCard key={u.id} u={u} onChanged={reload} />)}</Col>)}</Load>
      </Page>
    </Frame>
  );
}
const roleLabel = (role: string) => (({ OWNER_ADMIN: t.owner, SUB_ADMIN: t.staff, RESIDENT: t.resident, GUARD: t.guard }) as Record<string, string>)[role] ?? t.operator;
function UserCard({ u, onChanged }: { u: Rec; onChanged: () => Promise<void> }) {
  const { nav } = useOps(), who = u.phone ?? u.email ?? '', resident = u.role === 'RESIDENT', ok = !u.removed && u.active;
  const run = async (action: 'disable' | 'enable' | 'remove') => {
    const [title, body] = action === 'disable' ? [t.disableLogin, t.disableBody(who)] : action === 'enable' ? [t.enableLogin, t.enableBody(who)] : [t.removeAccount, t.removeBody(who)];
    if (await askReason({ title, body, danger: action !== 'enable', send: (reason) => api.post(`/ops/users/${u.id}/${action}`, { reason }) })) { toast(t.done); await onChanged(); }
  };
  return (
    <Card pad={16}>
      <Row wrap style={{ columnGap: 16, rowGap: 10 }}>
        <Box w={360}>
          <T w={600}>{`${resident ? t.resident : (u.name ?? '')} · ${roleLabel(u.role)}`}</T><T sel>{joined(u.phone, u.email)}</T>{u.orgName && <T c={C.link} onPress={() => nav.push('/organizations/' + u.orgId)} style={{ paddingVertical: 4 }}>{u.orgName}</T>}
          <T s={12} c={C.textMuted}>{t.userDates(fmtDate(u.createdAt), u.lastSignIn ? fmtDateTime(u.lastSignIn) : '—')}</T>
        </Box>
        <Chip label={u.removed ? t.removed : u.active ? t.active : t.disabled} t={ok ? 'success' : 'danger'} />
        {!u.removed && u.role !== 'SUPER_ADMIN' && (
          <>
            {u.active ? <Btn kind="outlined" testID={'disable-' + u.id} label={t.disableLogin} onPress={() => void run('disable')} /> : <Btn kind="outlined" testID={'enable-' + u.id} label={t.enableLogin} onPress={() => void run('enable')} />}
            {resident && <Btn kind="text" danger testID={'remove-' + u.id} label={t.removeAccount} onPress={() => void run('remove')} />}
          </>
        )}
      </Row>
    </Card>
  );
}

const day = (at: string) => isoDate(new Date(at));
/** A start date opens that morning; an end date closes that night; a date that was not changed keeps its time. */
export function announcementBody(v: Rec, a?: Rec) {
  const e = toDate(v.ends); e.setHours(23, 59);
  return { message: v.message.trim(), planCode: v.plan, startsAt: a && day(a.startsAt) === v.starts ? a.startsAt : toDate(v.starts).toISOString(), endsAt: a && day(a.endsAt) === v.ends ? a.endsAt : e.toISOString() };
}
/** P1-OPS-08: a banner for owners (all, or one plan) between two dates. */
export function AnnouncementsScreen() {
  const q = useLoad(() => api.getList('/ops/announcements'), 'announcements', { keep: true }), now = new Date();
  const edit = async (a?: Rec) => { if (await openDialog((close) => <AnnouncementDialog a={a} close={close} />)) await q.reload(); };
  return (
    <Frame title={t.navAnnouncements} subtitle={t.announcementsSubtitle}>
      <Load of={q}>
        {(list, reload) => (
          <Page gap={10}>
            <Btn testID="newAnnouncement" icon="add" label={t.newAnnouncement} style={start} onPress={() => void edit()} />{!list.length && <EmptyState icon="campaign_outlined" message={t.noAnnouncements} />}
            {list.map((a) => (
              <Card key={a.id} pad={16}>
                <Row wrap gap={8}>
                  <View style={{ flexGrow: 1, flexBasis: 220, flexShrink: 1, gap: 4 }}><T>{a.message}</T><T s={12} c={C.textMuted}>{`${a.planCode ? t.planOwners(a.planCode) : t.allOwners} · ${fmtDate(a.startsAt)} – ${fmtDate(a.endsAt)}`}</T></View>
                  {now > new Date(a.endsAt) ? <Chip label={t.ended} t="neutral" /> : now < new Date(a.startsAt) ? <Chip label={t.scheduled} t="warning" /> : <Chip label={t.live} t="success" />}
                  <IconBtn n="edit_outlined" label={t.edit} onPress={() => void edit(a)} /><IconBtn n="delete_outline" label={t.delete} onPress={async () => { if (await write(() => api.delete('/ops/announcements/' + a.id))) await reload(); }} />
                </Row>
              </Card>
            ))}
          </Page>
        )}
      </Load>
    </Frame>
  );
}
function AnnouncementDialog({ a, close }: { a?: Rec; close: Close }) {
  const f = useForm<Rec>({ message: a?.message ?? '', plan: a?.planCode ?? null, starts: a ? day(a.startsAt) : today(), ends: a ? day(a.endsAt) : addDays(today(), 7) }), from = addDays(today(), -365), to = addDays(today(), 730);
  return (
    <FormDialog title={a ? t.editAnnouncement : t.newAnnouncement} saveLabel={t.save} width={480} close={close} f={f} save={() => { const body = announcementBody(f.v, a); return a ? api.put('/ops/announcements/' + a.id, body) : api.post('/ops/announcements', body); }}>
      <Field f={f} k="message" label={t.message} lines={3} maxLength={500} rule={required} /><SelectField<string | null> f={f} k="plan" label={t.audience} options={[{ value: null, label: t.allOwners }, ...PLANS.map((p) => ({ value: p, label: t.planOwners(p) }))]} />
      <DateField f={f} k="starts" label={t.startsOn('').trim()} first={from} last={to} /><DateField f={f} k="ends" label={t.endsOn('').trim()} first={f.v.starts} last={to} />
    </FormDialog>
  );
}
