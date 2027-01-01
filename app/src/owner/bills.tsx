// P1-BILL, P1-UX-07: who has to pay, how much and for what. Unpaid bills first; the money is taken in the list.
import React, { useState } from 'react';
import { Pressable, View } from 'react-native';
import { fmtDate, fmtPeriod, inr, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { db, rows } from '../core/session';
import { use } from '../core/store';
import { Btn, Card, Col, EmptyState, IconTile, Line, Row, T } from '../ui/base';
import { Input } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { C, usePhone } from '../ui/theme';
import { adhocDialog, generateDialog, recordPaymentDialog } from './billing_dialogs';
import { Count } from './meters';
import { reminded } from './todo';
import { ContactButtons, fetched, flatLabel, flatWhere, Frame, Go, liveProperties, Load, Page, selectedProperty, t, useOwner } from './ui';

const OPEN = ['UNPAID', 'PARTIAL', 'OVERDUE'], MAX = 300;
const left = (i: Rec) => num(i.total) - num(i.amount_paid), sum = (l: Rec[]) => l.reduce((a, i) => a + left(i), 0);
const daysLate = (i: Rec) => Math.max(1, Math.round((Date.parse(today()) - Date.parse(i.due_date)) / 864e5));
/** "Rent · Jan 2027", or what the other bill is for. */
const whatFor = (i: Rec): string => (i.period ? `${t.enumLabel('RENT')} · ${fmtPeriod(i.period)}` : [...new Set(((i.invoice_items ?? []) as Rec[]).map((x) => (x.charge_type === 'OTHER' ? x.description : t.enumLabel(x.charge_type))))].join(', ') || t.enumLabel(i.kind));
const iconOf = (i: Rec) => (i.invoice_items?.[0]?.charge_type === 'ELECTRICITY' && !i.period ? 'bolt' : i.period ? 'home_outlined' : 'receipt_long_outlined');

type Tab = 'open' | 'late' | 'paid' | 'cancelled';
export function InvoicesScreen() {
  const { nav } = useOwner(), property = use(selectedProperty).id, [tab, setTab] = useState<Tab>('open'), [q, setQ] = useState('');
  const load = useLoad(async () => {
    const bills = () => db.from('invoices').select('*,flats(number,property_id,blocks(name),properties(name)),occupants(name,phone),invoice_items(charge_type,description)');
    // every unpaid bill, and the newest of the others. ponytail: paid ones stop at 300; older ones are on the flat's page
    const [open, done] = await Promise.all([rows(bills().in('status', OPEN).order('due_date').limit(1000)), rows(bills().in('status', ['PAID', 'CANCELLED']).order('issue_date', { ascending: false }).order('invoice_no', { ascending: false }).limit(MAX))]);
    return { open: open.filter((i) => OPEN.includes(i.status)).sort((a, b) => String(a.due_date).localeCompare(b.due_date)), done: done.filter((i) => !OPEN.includes(i.status)) };
  }, 'bills', { keep: true });
  const generate = async () => { const list = await fetched(liveProperties); if (list && (await generateDialog(list))) await load.reload(); };
  return (
    <Frame title={t.navInvoices} actions={<Btn icon="add" label={t.adhocInvoice} onPress={() => void adhocDialog().then((ok) => (ok ? load.reload() : undefined))} />}>
      <Load of={load}>
        {(d, reload) => {
          const here = (l: Rec[]) => l.filter((i) => !property || i.flats?.property_id === property), open = here(d.open), done = here(d.done);
          const lists: Record<Tab, Rec[]> = { open, late: open.filter((i) => i.status === 'OVERDUE'), paid: done.filter((i) => i.status === 'PAID'), cancelled: done.filter((i) => i.status === 'CANCELLED') };
          const words = q.trim().toLowerCase(), list = lists[tab].filter((i) => !words || `${flatWhere(i.flats)} ${i.occupants?.name ?? ''} ${i.invoice_no}`.toLowerCase().includes(words));
          const count = (v: Tab, label: string, color: string, money = 0) => <Count testID={'show-' + v} n={d.done.length >= MAX && v === 'paid' ? `${lists[v].length}+` : lists[v].length} label={label} color={lists[v].length ? color : C.text} money={money} on={tab === v} onPress={() => setTab(v)} />;
          const take = async (i: Rec) => { if (await recordPaymentDialog(i)) await reload(); };
          return (
            <Page>
              <Row gap={10} style={{ alignItems: 'stretch' }}>{count('open', t.mtrNotPaid, C.text, sum(lists.open))}{count('late', t.billLate, C.danger, sum(lists.late))}{count('paid', t.enumLabel('PAID'), C.success)}</Row>
              {open.length + done.length > 4 && <Input testID="billSearch" placeholder={t.mtrSearch} aria-label={t.mtrSearch} value={q} onChange={setQ} suffix={<View style={{ paddingRight: 14 }}><Ic n="search" size={20} color={C.textMuted} /></View>} />}
              {tab === 'cancelled' && <T s={16} w={600}>{t.billCancelled(lists.cancelled.length)}</T>}
              {list.length > 0 ? <Card pad={0}>{list.map((i, n) => <View key={i.id}>{n > 0 && <Line />}<BillRow i={i} open={() => nav.push('/invoices/' + i.id)} take={() => take(i)} /></View>)}</Card>
                : <EmptyState icon={words ? 'search_off' : 'receipt_long_outlined'} message={words ? t.searchNoMatch(q) : open.length + done.length > 0 && (tab === 'open' || tab === 'late') ? t.billsAllPaid : t.noInvoices} />}
              <Card pad={0}>
                <Go icon="auto_awesome_outlined" label={t.generateInvoices} sub={t.billAuto} onPress={generate} />
                {tab !== 'cancelled' && lists.cancelled.length > 0 && <><Line /><Go icon="block" label={t.billCancelled(lists.cancelled.length)} onPress={() => setTab('cancelled')} /></>}
              </Card>
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
/** One bill: a tap opens it. Unpaid: take the money, call or send a reminder. */
function BillRow({ i, open, take }: { i: Rec; open: () => void; take: () => unknown }) {
  const phone = usePhone(), owed = OPEN.includes(i.status), late = i.status === 'OVERDUE', name = i.occupants?.name as string | undefined, flat = flatLabel(i.flats);
  const actions = owed && (
    <Row gap={8} style={phone ? { paddingLeft: 14, paddingRight: 8, paddingBottom: 12 } : { paddingRight: 8 }}>
      <Btn testID={'takeMoney-' + i.id} icon="payments_outlined" label={t.ckTakeMoney} onPress={take} style={phone && { flex: 1 }} />
      <ContactButtons phone={i.occupants?.phone} name={name ?? ''} onContact={late ? () => reminded.add(i.flat_id) : undefined} message={(m) => (late ? m.overdueMessage(name ?? '', inr(left(i)), flat) : m.billRemind(name ?? '', inr(left(i)), flat, fmtDate(i.due_date)))} />
    </Row>
  );
  return (
    <View style={phone ? undefined : { flexDirection: 'row', alignItems: 'center' }}>
      <Pressable testID={'bill-' + i.id} role="button" onPress={open} style={({ pressed }) => ({ flexGrow: phone ? undefined : 1, flexShrink: 1, flexBasis: phone ? undefined : 0, flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 72, paddingHorizontal: 14, paddingVertical: 12, opacity: pressed ? 0.7 : 1 })}>
        <IconTile n={iconOf(i)} t={late ? 'danger' : i.status === 'PAID' ? 'success' : 'primary'} />
        <View style={{ flex: 1, minWidth: 0 }}>
          <T s={16} w={600} max={1}>{name ?? flat}</T>
          <T s={13} c={C.textSecondary} max={2}>{[name && flat, whatFor(i)].filter(Boolean).join(' · ')}</T>
          {owed ? <T s={13} w={late ? 600 : 400} c={late ? C.danger : C.textMuted}>{late ? t.daysLate(daysLate(i)) : t.billPayBy(fmtDate(i.due_date))}</T> : <T s={12} c={C.textMuted}>{i.invoice_no}</T>}
          {owed && num(i.amount_paid) > 0 && <T s={12} c={C.textMuted}>{t.billPart(inr(i.amount_paid), inr(i.total))}</T>}
        </View>
        <Col style={{ alignItems: 'flex-end' }}><T s={18} w={600} c={late ? C.danger : i.status === 'PAID' ? C.success : undefined} strike={i.status === 'CANCELLED'}>{inr(owed ? left(i) : i.total)}</T></Col>
      </Pressable>
      {actions}
    </View>
  );
}
