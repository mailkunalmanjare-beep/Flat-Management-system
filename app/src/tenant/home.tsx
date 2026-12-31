// Port of resident_app/lib/screens/home_screen.dart (P2-RBL-01).
import React, { useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { daysBetween, fmtDate, fmtPeriod, inr, monthName, num, today } from '../core/format';
import { billMonth, billOverdue, monthTracker, type MonthState } from '../core/money';
import { RoundButtons, Btn, Card, CardHeader, Chip, Col, H2, IconTile, Row, T, Tile } from '../ui/base';
import { Kpi, KpiGrid, MonthTracker, type TrackerLabels } from '../ui/data';
import { Select } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { act, toast } from '../ui/overlay';
import { Page, Split, usePanel } from '../ui/shell';
import { C, R, tone, usePhone, type Tone } from '../ui/theme';
import { figures, graceEnd, monthsBack, openOf, type Dash } from './dash';
import { payFlow } from './pay';
import { loadKyc } from './profile';
import { loadProofs, ProofGate, proofWaiting } from './proofs';
import { db, razorpayOn, row, rows, type Rec, type TenantSession } from './session';
import { billTitle, complaintTone, Frame, invoiceTone, LoadedPage, openPdf, useT, useTenant, type Texts } from './ui';

const short = (d: string) => fmtDate(d).slice(0, 6);
const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

async function load(s: TenantSession): Promise<Dash> {
  const occ = s.occupantId;
  const [invoices, payments, leases, notices, complaints, settings, proofs, kyc, advances] = await Promise.all([
    rows(db.from('invoices').select('id, invoice_no, kind, period, total, amount_paid, due_date, grace_days, status, invoice_items(charge_type, description, amount)').eq('occupant_id', occ).neq('status', 'CANCELLED').order('due_date')),
    rows(db.from('payments').select('id, invoice_id, amount, type, paid_at, receipt_no, reverses_payment_id').eq('occupant_id', occ)),
    rows(db.from('leases').select('id, monthly_rent, due_day, start_date, end_date, deposits(id, amount, received, refunded, status)').eq('occupant_id', occ).eq('status', 'ACTIVE')),
    rows(db.from('notices').select('id, title, body, published_at, notice_reads(user_id)').order('published_at', { ascending: false }).limit(3)),
    rows(db.from('complaints').select('id, title, category, status, created_at').eq('flat_id', s.flatId!).neq('status', 'CLOSED').order('created_at', { ascending: false }).limit(3)),
    row(db.from('org_settings').select('razorpay_key_id, upi_id').maybeSingle()),
    loadProofs(occ), loadKyc(occ), rows(db.from('v_advance').select('left_amount').eq('occupant_id', occ)),
  ]);
  return {
    advance: advances.reduce((n, a) => n + num(a.left_amount), 0),
    invoices, payments, notices, complaints, proofs, dues: invoices.filter((b) => ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(b.status)), lease: leases[0] ?? null,
    kycStatus: kyc.occ.kyc_status ?? 'NOT_SUBMITTED', kycReason: kyc.occ.kyc_reject_reason, online: razorpayOn(settings) || settings?.upi_id != null,
  };
}

export function HomeScreen() {
  const { s, t, nav } = useTenant(), phone = usePhone(), panel = usePanel() - 56;
  const first = (s.me?.name ?? '').trim().split(' ')[0], h = new Date().getHours(), now = new Date(), flat = s.flatLabel(s.flat);
  const hello = h < 12 ? t.goodMorning(first) : h < 17 ? t.goodAfternoon(first) : t.goodEvening(first);
  const q = useLoad(() => load(s), 'dashboard:' + s.flatId, { keep: true, tick: s.moneyTick });
  return (
    <LoadedPage of={q} title={hello}>
      {(d, reload) => {
        const f = figures(d), pay = () => nav.go('/pay');
        const payDeposit = async () => { if (await payFlow(s, t, nav, { leaseId: d.lease!.id, balance: f.depositDue, title: t.securityDeposit })) await reload(); };
        return (
          <Frame title={hello} subtitle={phone ? flat : `${flat} · ${DAYS[now.getDay()]}, ${fmtDate(now)}`} wide
            actions={phone ? undefined : <><Btn kind="outlined" icon="add" label={t.raiseComplaint} onPress={() => nav.go('/complaints/new')} />{d.dues.length > 0 && d.online && <Btn label={t.payAmount(inr(f.totalDue))} onPress={pay} />}</>}>
            <Page gap={20}>
              <KycBanner status={d.kycStatus} reason={d.kycReason} onPress={() => nav.go('/more/profile')} />
              {d.advance > 0 && <Card pad={14}><Row gap={12}><IconTile n="savings_outlined" t="success" /><Col flex><T s={13} c={C.textMuted}>{t.advanceRent}</T><T s={18} w={600}>{inr(d.advance, true)}</T><T s={13} c={C.textMuted}>{t.advancePays}</T></Col></Row></Card>}
              <Kpis d={d} f={f} onPay={pay} quick={phone && <RoundButtons items={[...(d.dues.length > 0 && d.online ? [{ icon: 'payments_outlined', label: t.payNow, onPress: pay }] : []), { icon: 'build_outlined', label: t.raiseComplaint, onPress: () => nav.go('/complaints/new') }, { icon: 'receipt_long_outlined', label: t.navPayments, onPress: () => nav.go('/payments') }, { icon: 'folder_outlined', label: t.documents, onPress: () => nav.go('/more/documents') }]} />} />
              <Split flex={[3, 2]} wide={panel >= 900}><RentChart d={d} /><UnpaidBills d={d} f={f} onPayAll={pay} onPayDeposit={payDeposit} /></Split>
              <Split flex={[1, 1, 1]} wide={panel >= 900}><Notices d={d} /><Complaints d={d} /><LeaseCard lease={d.lease} /></Split>
              <Record d={d} />
            </Page>
          </Frame>
        );
      }}
    </LoadedPage>
  );
}

/** ADR-036: the tenant's KYC stage: complete it, under review, rejected with the owner's reason, or verified. */
export function KycBanner({ status, reason, onPress }: { status: string; reason?: string | null; onPress?: () => void }) {
  const t = useT(), phone = usePhone();
  if (status === 'APPROVED') return <Row gap={8} style={{ alignSelf: 'flex-start', paddingHorizontal: 12, paddingVertical: 7, borderRadius: 99, backgroundColor: C.successSoft }}><Ic n="verified" size={18} color={C.success} /><T w={600} c={C.success}>{t.kycVerified}</T></Row>;
  const [tn, icon, title, body] = (status === 'SUBMITTED' ? ['info', 'hourglass_top', t.kycUnderReview, t.kycUnderReviewBody] : status === 'REJECTED' ? ['danger', 'error_outline', t.kycRejected, reason ?? ''] : ['warning', 'verified_user_outlined', t.completeKyc, t.completeProfileBody]) as [Tone, string, string, string];
  const fg = tone[tn][0], action = onPress && status !== 'SUBMITTED' ? <T w={600} c={fg}>{status === 'REJECTED' ? t.fixNow : t.start}</T> : null;
  return (
    <View style={{ backgroundColor: tone[tn][1], borderRadius: R.lg }}>
      <Tile pad={16} lead={<Ic n={icon} size={24} color={fg} />} onPress={onPress} title={<T w={600} c={status === 'REJECTED' ? fg : undefined}>{title}</T>} sub={<>{!!body && <T c={C.textSecondary}>{body}</T>}{phone && action}</>} trail={!phone && action} />
    </View>
  );
}

function Kpis({ d, f, onPay, quick }: { d: Dash; f: ReturnType<typeof figures>; onPay: () => void; quick: ReactNode }) {
  const { t, nav } = useTenant(), now = new Date(), { lease } = d, { totals, deposit } = f;
  const onTime = monthTracker(now.getFullYear(), d.invoices, d.payments, now).filter((m) => m.state === 'paid' && !m.late).length, notOverdue = d.dues.filter((b) => !billOverdue(b, now));
  // "₹8,500 overdue · ₹14,850 by 12 Dec"; nothing due: "All paid" and the next rent
  const caption = [
    totals.overdue > 0 && t.overdueAmount(inr(totals.overdue)), totals.pending > 0 && notOverdue.length && t.amountBy(inr(totals.pending), short(graceEnd(notOverdue[0]))),
    !d.dues.length && f.nextRentDate && lease && t.nextRent(inr(lease.monthly_rent), fmtDate(f.nextRentDate)), d.dues.length > 0 && !d.online && t.onlineNotSetUp,
  ].filter(Boolean).join(' · ');
  const hero = <Kpi large hero art="home" label={d.dues.length ? t.totalDue : t.allPaidCheck} value={inr(f.totalDue)} caption={caption || t.allPaid} onPress={d.dues.length && d.online ? onPay : () => nav.go('/bills')} />;
  const rest = <>
      <Kpi large label={t.monthlyRent} value={lease ? inr(lease.monthly_rent) : '—'} caption={f.maintenance > 0 ? t.plusMaintenance(inr(f.maintenance)) : null} onPress={() => nav.go('/more/lease')} />
      <Kpi large label={t.securityDeposit} value={inr(deposit?.amount ?? 0)} caption={!deposit ? t.noDeposit : f.depositDue > 0 ? t.depositToPayCaption(inr(f.depositDue)) : lease && t.heldSince(fmtDate(lease.start_date))} onPress={() => nav.go('/payments')} />
      <Kpi large label={t.paidThisYear} value={inr(totals.paidThisYear)} positive={totals.paidThisYear > 0} caption={t.billsPaidOnTime(onTime)} onPress={() => nav.go('/payments')} />
    </>;
  return quick ? <><KpiGrid>{hero}</KpiGrid>{quick}<KpiGrid>{rest.props.children}</KpiGrid></> : <KpiGrid>{hero}{rest.props.children}</KpiGrid>;
}

/** One bar per month for that month's bill: blue when paid in time, light when part paid or late, a grey stub when nothing was paid. */
function RentChart({ d }: { d: Dash }) {
  const t = useT(), phone = usePhone(), now = new Date(), y = now.getFullYear(), PLOT = 170;
  const by = new Map(d.invoices.filter((i) => i.period && i.kind !== 'ADHOC').map((i) => [i.period as string, i])), peak = Math.max(0, ...d.invoices.map((i) => num(i.total)));
  const late = new Set([y - 1, y].flatMap((k) => monthTracker(k, d.invoices, d.payments, now).filter((r) => r.late).map((r) => r.month)));
  const legend = (c: string, l: string) => <Row gap={6}><View style={{ width: 10, height: 10, borderRadius: 3, backgroundColor: c }} /><T s={12} c={C.textMuted}>{l}</T></Row>;
  const months = monthsBack(12), say = (m: string) => `${fmtPeriod(m)} · ${by.has(m) ? `${inr(by.get(m)!.amount_paid)} / ${inr(by.get(m)!.total)}` : '—'}`;
  return (
    <Card style={{ flexGrow: 1 }} gap={24}>
      <Row wrap between gap={6}><H2>{t.paymentsLast12}</H2><Row gap={14}>{legend(C.primary, t.paidOnTime)}{legend(C.primaryMuted, t.partOrLate)}</Row></Row>
      <View role="img" aria-label={months.map(say).join(', ')} style={{ flexDirection: 'row', alignItems: 'flex-end' }}>
        {months.map((m) => {
          const i = by.get(m), paid = num(i?.amount_paid), full = i?.status === 'PAID' && !late.has(m);
          return (
            <View key={m} {...({ title: say(m) } as any)} style={{ flex: 1, alignItems: 'center', gap: 8 }}>
              <View style={{ width: '70%', maxWidth: 28, height: !peak || paid <= 0 ? 6 : Math.min(PLOT, Math.max(12, (paid / peak) * PLOT)), borderRadius: 99, backgroundColor: paid <= 0 ? C.border : full ? C.primary : C.primaryMuted }} />
              <T s={11} c={C.textMuted} max={1}>{phone ? monthName(m)[0] : monthName(m)}</T>
            </View>
          );
        })}
      </View>
    </Card>
  );
}

function UnpaidBills({ d, f, onPayAll, onPayDeposit }: { d: Dash; f: ReturnType<typeof figures>; onPayAll: () => void; onPayDeposit: () => unknown }) {
  const { t, nav } = useTenant(), dep = f.deposit, nothing = !d.dues.length && f.depositDue <= 0;
  const item = (key: string, title: string, sub: string, amount: number, status: ReactNode, proof: Rec | undefined, onPay: () => unknown, onPress: () => unknown) => (
    <Pressable key={key} role="button" onPress={() => void act(onPress)} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 10, padding: 14, borderRadius: R.lg, backgroundColor: pressed ? C.primarySoft : C.surfaceAlt })}>
      <Col flex gap={2}><T w={500}>{title}</T><T s={12} c={C.textMuted}>{sub}</T></Col>
      <View style={{ alignItems: 'flex-end', gap: 5, maxWidth: '55%' }}><T s={16} w={600}>{inr(amount)}</T>{status}{d.online && <ProofGate proof={proof}><Btn small label={t.payNow} onPress={onPay} /></ProofGate>}</View>
    </Pressable>
  );
  return (
    <Card style={{ flexGrow: 1 }} gap={12}>
      <CardHeader title={t.unpaidBills} trailing={<Link label={t.allBills} onPress={() => nav.go('/bills')} />} />
      {nothing && <View style={{ alignItems: 'center', paddingVertical: 24, gap: 8 }}><Ic n="check_circle" size={36} color={C.success} /><T w={600}>{t.allPaidCheck}</T>{f.lastReceipt && <T s={12} c={C.textMuted}>{t.lastReceipt(f.lastReceipt.receipt_no)}</T>}</View>}
      {d.dues.map((b) => item(b.id, billTitle(b), b.status === 'OVERDUE' ? t.balanceDueOn(short(b.due_date)) : t.graceTill(short(graceEnd(b))), openOf(b), <Chip label={t.invoiceStatus(b.status)} t={invoiceTone(b.status)} />, d.proofs[b.id], () => nav.go('/pay?invoice=' + b.id), () => nav.go('/bills/' + b.id)))}
      {f.depositDue > 0 && item('dep', t.securityDeposit, t.depositLine(inr(dep!.received), inr(dep!.amount), inr(dep!.refunded)), f.depositDue, <Chip label={t.invoiceStatus(num(dep!.received) > 0 ? 'PARTIAL' : 'UNPAID')} t="warning" />, d.proofs[dep!.id], onPayDeposit,
        () => (!d.online ? toast(t.onlineNotSetUp) : proofWaiting(d.proofs[dep!.id]) ? undefined : onPayDeposit()))}
      {!nothing && !d.online ? <T c={C.textMuted}>{t.onlineNotSetUp}</T> : d.dues.length > 0 && <Btn label={t.payAmount(inr(f.totalDue))} onPress={onPayAll} />}
    </Card>
  );
}

export const trackerLabels = (t: Texts): TrackerLabels => ({
  month: t.monthColumn, billed: t.billed, paid: t.paid, balance: t.balance, dueDate: t.dueDateColumn, paidOn: t.paidOnColumn, status: t.statusColumn, receipt: t.receiptColumn, late: t.lateTag,
  state: (s: MonthState) => ({ paid: t.paid, partPaid: t.stPartPaid, notPaid: t.stNotPaid, overdue: t.tabOverdue, upcoming: t.stUpcoming, noBill: t.stNoBill })[s],
});
/** Month-by-month record of a chosen year. */
function Record({ d }: { d: Dash }) {
  const { s, t } = useTenant(), y = new Date().getFullYear(), [year, setYear] = useState(y);
  const first = Math.min(y, ...(d.lease ? [+d.lease.start_date.slice(0, 4)] : []), ...d.invoices.map((i) => +billMonth(i).slice(0, 4)));
  return (
    <Card gap={12}>
      <CardHeader title={t.monthlyRecord} trailing={<View style={{ width: 110 }}><Select value={year} onChange={setYear} hint={t.monthlyRecord} options={Array.from({ length: y - first + 1 }, (_, i) => ({ value: y - i, label: String(y - i) }))} /></View>} />
      <MonthTracker rows={monthTracker(year, d.invoices, d.payments, new Date())} labels={trackerLabels(t)} onReceipt={(p) => openPdf(s, `/resident/payments/${p.id}/receipt`, p.receipt_no)} />
    </Card>
  );
}

function Notices({ d }: { d: Dash }) {
  const { t, nav } = useTenant(), go = () => nav.go('/notices');
  return (
    <Card style={{ flexGrow: 1 }} gap={4}>
      <CardHeader title={t.latestNotices} trailing={<Link label={t.seeAll} onPress={go} />} />
      {!d.notices.length && <T c={C.textMuted}>{t.noNotices}</T>}
      {d.notices.map((n) => <Line3 key={n.id} icon="campaign_outlined" title={n.title} sub={fmtDate(n.published_at)} onPress={go} trail={!n.notice_reads.length && <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: C.primary }} />} />)}
    </Card>
  );
}
function Complaints({ d }: { d: Dash }) {
  const { t, nav } = useTenant();
  return (
    <Card style={{ flexGrow: 1 }} gap={4}>
      <CardHeader title={t.myComplaints} trailing={<Link label={t.seeAll} onPress={() => nav.go('/complaints')} />} />
      {!d.complaints.length && <T c={C.textMuted}>{t.noOpenComplaints}</T>}
      {d.complaints.map((c) => <Line3 key={c.id} icon="build_outlined" tn="warning" title={c.title} sub={`${t.complaintCategory(c.category)} · ${fmtDate(c.created_at)}`} onPress={() => nav.go('/complaints/' + c.id)} trail={<Chip label={t.complaintStatus(c.status)} t={complaintTone(c.status)} />} />)}
    </Card>
  );
}
const Line3 = ({ icon, tn, title, sub, trail, onPress }: { icon: string; tn?: Tone; title: string; sub: string; trail?: ReactNode; onPress: () => void }) => (
  <View style={{ borderTopWidth: 1, borderColor: C.divider }}><Tile lead={<IconTile n={icon} t={tn} />} onPress={onPress} title={<T w={500} max={2}>{title}</T>} sub={<T s={12} c={C.textMuted} max={1}>{sub}</T>} trail={trail} /></View>
);
function LeaseCard({ lease: l }: { lease: Rec | null }) {
  const { t, nav } = useTenant(), total = l?.end_date ? Math.max(1, daysBetween(l.start_date, l.end_date)) : 0;
  return (
    <Card dark style={{ flexGrow: 1, justifyContent: 'space-between' }} gap={24}>
      <Col gap={12}>
        <CardHeader title={t.myLease} trailing={l && <Chip label={t.active} t="success" />} />
        {!l ? <T c={C.navyMuted}>{t.noLease}</T> : <T c={C.navyMuted}>{`${fmtDate(l.start_date)} – ${l.end_date ? fmtDate(l.end_date) : t.noEndDate}`}</T>}
        {total > 0 && <><Bar value={daysBetween(l!.start_date, today()) / total} /><T s={13} c={C.navyMuted}>{t.daysLeft(Math.max(0, daysBetween(today(), l!.end_date)))}</T></>}
      </Col>
      <Pressable role="button" onPress={() => nav.go('/more/lease')} style={{ minHeight: 46, borderRadius: 99, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primaryMuted }}><T w={500} c={C.navy}>{t.viewLease}</T></Pressable>
    </Card>
  );
}
export const Bar = ({ value, h = 6, color = C.primaryMuted }: { value: number; h?: number; color?: string }) => <View style={{ height: h, borderRadius: 99, backgroundColor: 'rgba(255,255,255,0.25)', overflow: 'hidden' }}><View style={{ height: h, borderRadius: 99, width: `${Math.min(1, Math.max(0, value)) * 100}%`, backgroundColor: color }} /></View>;
const Link = ({ label, onPress }: { label: string; onPress: () => void }) => <Pressable role="link" hitSlop={14} onPress={onPress}><T s={13} w={500} c={C.link}>{label}</T></Pressable>;
