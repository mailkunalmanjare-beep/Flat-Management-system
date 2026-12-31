// Port of resident_app/lib/screens/bills_screen.dart (P2-RBL-02, P2-RBL-06).
import React, { useState, type ReactNode } from 'react';
import { ScrollView, View } from 'react-native';
import { fmtDate, fmtPeriod, inr, num, toDate } from '../core/format';
import { livePayments } from '../core/money';
import { saveBytes } from '../device';
import { Btn, Card, CardHeader, Chip, Col, EmptyState, H2, Row, T } from '../ui/base';
import { PillTabs, Table } from '../ui/data';
import { Loaded, useLoad } from '../ui/loaded';
import { usePage } from '../ui/routes';
import { Page, usePanel } from '../ui/shell';
import { C, R, usePhone } from '../ui/theme';
import { depositOf, openOf, sumOpen } from './dash';
import { loadProofs, ProofGate } from './proofs';
import { db, row, rows, type Rec } from './session';
import { billTitle, Frame, invoiceTone, LoadedPage, Narrow, openPdf, useT, useTenant } from './ui';

/** Two columns that scroll on their own. */
function Sides({ left, right, flex }: { left: ReactNode; right: ReactNode; flex: [number, number] }) {
  const col = (x: ReactNode, n: number) => <ScrollView style={{ flex: n }} contentContainerStyle={{ paddingBottom: 28 }}>{x}</ScrollView>;
  return <View style={{ flex: 1, flexDirection: 'row', gap: 20, paddingHorizontal: 28 }}>{col(left, flex[0])}{col(right, flex[1])}</View>;
}

export function BillsScreen() {
  const { s, t, nav } = useTenant(), [tab, setTab] = useState(0), [sel, setSel] = useState<string>(), phone = usePhone(), side = usePanel() >= 1100;
  const q = useLoad(async () => {
    const [all, proofs] = await Promise.all([
      rows(db.from('invoices').select('id, invoice_no, kind, period, total, amount_paid, due_date, status, invoice_items(description)').eq('occupant_id', s.occupantId).neq('status', 'CANCELLED').order('due_date', { ascending: false })),
      loadProofs(s.occupantId),
    ]);
    return { all, proofs };
  }, 'bills:' + s.flatId, { keep: true, tick: s.moneyTick });
  return (
    <LoadedPage of={q} title={t.navBills}>
      {({ all, proofs }) => {
        const open = (b: Rec) => b.status !== 'PAID', late = (b: Rec) => b.status === 'OVERDUE', dues = all.filter(open);
        const bills = [all, dues.filter((b) => !late(b)), dues.filter(late), all.filter((b) => !open(b))][tab], chosen = bills.find((b) => b.id === sel) ?? bills.filter(open).at(-1) ?? bills[0];
        const table = !bills.length ? <EmptyState icon="receipt_long_outlined" message={t.noBills} /> : (
          <Table columns={[t.billColumn, t.monthColumn, t.dueColumn, t.amountLabel, t.balance, t.statusColumn, '']} numeric={[3, 4]} minWidth={760} phoneTitle={1} phoneTrailing={5}
            onRow={(i) => (side ? setSel(bills[i].id) : nav.push('/bills/' + bills[i].id))}
            rows={bills.map((b) => [
              <T w={b === chosen && side ? 600 : undefined}>{b.invoice_no}</T>, billTitle(b), fmtDate(b.due_date), inr(b.total, true), <T w={600}>{inr(openOf(b), true)}</T>, <Chip label={t.invoiceStatus(b.status)} t={invoiceTone(b.status)} />,
              open(b) && <View style={{ alignSelf: 'flex-end' }}><ProofGate proof={proofs[b.id]}><Btn small label={t.payNow} onPress={() => nav.go('/pay?invoice=' + b.id)} /></ProofGate></View>,
            ])} />
        );
        return (
          <Frame title={t.navBills} subtitle={dues.length ? t.dueAcross(inr(sumOpen(dues)), dues.length) : t.allPaidCheck} wide
            actions={<><PillTabs labels={[t.tabAll, t.tabUnpaid, t.tabOverdue, t.tabPaid]} selected={tab} onSelect={setTab} />{phone && <Btn kind="outlined" small icon="receipt_long_outlined" label={t.navPayments} onPress={() => nav.push('/payments')} />}</>}>
            {side && chosen ? <Sides flex={[3, 2]} left={table} right={<BillDetail key={chosen.id} id={chosen.id} />} /> : <Page>{table}</Page>}
          </Frame>
        );
      }}
    </LoadedPage>
  );
}

/** One bill: total / paid / balance, its lines, the latest payment, PDF and Pay. */
function BillDetail({ id }: { id: string }) {
  const { s, t, nav } = useTenant();
  const q = useLoad(async () => {
    const [inv, proof] = await Promise.all([
      row(db.from('invoices').select('*, invoice_items(description, charge_type, qty, rate, amount), payments(id, amount, mode, paid_at, receipt_no, type)').eq('id', id).single()),
      rows(db.from('payment_proofs').select('amount, status, reject_reason').eq('invoice_id', id).order('created_at', { ascending: false }).limit(1)),
    ]);
    return { inv: inv!, proof: proof[0] };
  }, 'bill:' + id, { keep: true, tick: s.moneyTick });
  return (
    <Loaded of={q} retry={t.retry}>
      {({ inv, proof }) => {
        const balance = openOf(inv), last = [...inv.payments].sort((a: Rec, b: Rec) => (a.paid_at < b.paid_at ? 1 : -1)).find((p: Rec) => num(p.amount) > 0);
        const tile = (l: string, v: unknown, fg: string, bg: string) => <View style={{ flex: 1, minWidth: 0, padding: 12, borderRadius: R.md, backgroundColor: bg }}><T s={12} c={fg}>{l}</T><T s={inr(v, true).length > 11 ? 13 : 17} w={600} c={fg} max={1}>{inr(v, true)}</T></View>;
        const line = (k: string, l: string, v: unknown, w: 400 | 600 = 400) => <Row key={k} gap={10} style={{ paddingVertical: 14, borderBottomWidth: 1, borderColor: C.border }}><View style={{ flex: 1 }}><T s={15} w={w}>{l}</T></View><T s={15} w={w === 600 ? 600 : 500}>{inr(v, true)}</T></Row>;
        return (
          <Card gap={12}>
            <Row top gap={8}><Col flex><H2>{billTitle(inv)}</H2><T s={12} c={C.textMuted}>{`${inv.invoice_no} · ${t.dueOn(fmtDate(inv.due_date))}`}</T></Col><Chip label={t.invoiceStatus(inv.status)} t={invoiceTone(inv.status)} /></Row>
            <Row gap={8} style={{ alignItems: 'stretch' }}>{tile(t.total, inv.total, C.text, C.surfaceAlt)}{tile(t.paid, inv.amount_paid, C.success, C.successSoft)}{tile(t.balance, balance, C.danger, C.dangerSoft)}</Row>
            <View>{inv.invoice_items.map((i: Rec, k: number) => line(String(k), i.description, i.amount))}{num(inv.discount) > 0 && line('d', t.discount, -num(inv.discount))}{line('t', t.total, inv.total, 600)}</View>
            {last && <View style={{ padding: 12, borderRadius: R.md, backgroundColor: C.surfaceAlt }}><T s={12}>{t.paidByOn(inr(last.amount), last.mode === 'ADVANCE' ? t.advanceRent : last.mode, fmtDate(last.paid_at)) + (last.receipt_no ? ` · ${last.receipt_no}` : '')}</T></View>}
            <Row wrap between gap={10}>
              <Btn kind="outlined" icon="download_outlined" label={t.pdf} onPress={() => openPdf(s, `/resident/invoices/${id}/pdf`, inv.invoice_no)} />
              {balance > 0 && inv.status !== 'CANCELLED' && <ProofGate proof={proof}><Btn label={t.payAmount(inr(balance, true))} onPress={() => nav.go('/pay?invoice=' + id)} /></ProofGate>}
            </Row>
          </Card>
        );
      }}
    </Loaded>
  );
}
export function BillScreen() { const { id } = usePage(); return <Frame title={useT().navBills}><Narrow><BillDetail id={id} /></Narrow></Frame>; }

/** Receipts with PDFs, the security deposit and this year's totals. */
export function PaymentsScreen() {
  const { s, t, nav } = useTenant(), side = usePanel() >= 1100, occ = s.occupantId;
  const q = useLoad(async () => {
    const [payments, leases, invoices] = await Promise.all([
      rows(db.from('payments').select('id, invoice_id, advance_id, type, amount, mode, paid_at, receipt_no, reverses_payment_id, invoices(invoice_no, period)').eq('occupant_id', occ).order('paid_at', { ascending: false })),
      rows(db.from('leases').select('start_date, deposits(amount, received, refunded, status)').eq('occupant_id', occ).eq('status', 'ACTIVE')),
      rows(db.from('invoices').select('total, amount_paid, period, status').eq('occupant_id', occ).neq('status', 'CANCELLED')),
    ]);
    return { payments, lease: leases[0], invoices };
  }, 'payments:' + s.flatId, { keep: true, tick: s.moneyTick });
  return (
    <LoadedPage of={q} title={t.paymentsTitle}>
      {({ payments: all, lease, invoices }) => {
        const payments = all.filter((p) => p.mode !== 'ADVANCE'); // the advance itself is in the list; what it paid is on the bills
        const year = new Date().getFullYear(), mine = livePayments(all).filter((p) => toDate(p.paid_at).getFullYear() === year), sum = (l: Rec[], k: string) => l.reduce((a, x) => a + num(x[k]), 0);
        const paid = sum(mine, 'amount'), billed = sum(invoices.filter((i) => (i.period ?? '').startsWith(String(year))), 'total'), due = sumOpen(invoices.filter((i) => i.status !== 'PAID')), dep = depositOf(lease);
        const what = (p: Rec) => (p.type === 'ADVANCE' ? t.advanceRent : p.type === 'DEPOSIT' ? t.deposit : p.type === 'REFUND' && p.advance_id ? t.advanceBack : p.type === 'REFUND' ? t.depositRefunded : p.type === 'REVERSAL' ? t.reversal : p.invoices?.period ? fmtPeriod(p.invoices.period) : '—');
        const table = !payments.length ? <EmptyState icon="payments_outlined" message={t.noPayments} /> : (
          <Table columns={[t.receiptLabel, t.dateColumn, t.forColumn, t.methodLabel, t.amountLabel, '']} numeric={[4]} flex={[4, 3, 3, 3, 3, 3]} minWidth={700} phoneTitle={2} phoneTrailing={4} onRow={(i) => nav.go('/payments/' + payments[i].id)}
            rows={payments.map((p) => [
              <T w={500} c={p.receipt_no ? C.link : C.textMuted}>{p.receipt_no ?? t.pendingReceipt}</T>, fmtDate(p.paid_at), what(p), p.mode ?? '—', <T w={600}>{inr(p.amount, true)}</T>,
              p.receipt_no && <View style={{ alignSelf: 'flex-end' }}><Btn kind="text" small icon="download_outlined" label={t.pdf} style={{ backgroundColor: C.surfaceAlt }} onPress={() => openPdf(s, `/resident/payments/${p.id}/receipt`, p.receipt_no)} /></View>,
            ])} />
        );
        const line = (k: string, v: number, color?: string, bold?: boolean) => <Row gap={8} style={{ paddingVertical: 16, borderBottomWidth: 1, borderColor: C.border }}><View style={{ flex: 1 }}><T s={bold ? 15 : 12} w={bold ? 600 : 400} c={bold ? undefined : C.textMuted}>{k}</T></View><T s={15} w={bold ? 600 : 400} c={color}>{inr(v, true)}</T></Row>;
        const cards = (
          <Col gap={16}>
            <Card dark gap={8}>
              <CardHeader title={t.securityDeposit} trailing={dep && <Chip label={t.held} t="success" />} />
              <T s={30} w={600} lh={1.25} c="#fff">{inr(dep ? num(dep.received) - num(dep.refunded) : 0, true)}</T><T s={13} c={C.navyMuted}>{dep ? t.depositNote(fmtDate(lease.start_date)) : t.noDeposit}</T>
            </Card>
            <Card><H2>{t.thisYear}</H2>{line(t.billed, billed)}{line(t.paid, paid, C.success)}{line(t.stillDue, due, due > 0 ? C.danger : undefined, true)}{due > 0 && <Btn style={{ marginTop: 16 }} label={t.payAmount(inr(due))} onPress={() => nav.go('/pay')} />}</Card>
          </Col>
        );
        return (
          <Frame title={t.paymentsTitle} subtitle={t.paidThisYearReceipts(inr(paid), payments.filter((p) => p.receipt_no && p.type !== 'REFUND' && toDate(p.paid_at).getFullYear() === year).length)} wide
            actions={payments.some((p) => p.receipt_no) && <Btn kind="outlined" icon="download_outlined" label={t.downloadAllReceipts} onPress={async () => saveBytes('receipts.zip', await s.api.getBytes(`/resident/flats/${s.flatId}/receipts.zip`), 'application/zip')} />}>
            {side ? <Sides flex={[5, 3]} left={table} right={cards} /> : <Page gap={20}>{cards}{table}</Page>}
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
