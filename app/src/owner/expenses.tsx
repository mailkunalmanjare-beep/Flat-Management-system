// P1-EXP-01..03, P1-UX-04: what the owner spent. Phones: one card with the month's total, where it went, and the days; the form is mostly taps.
import React, { useState, type ReactNode } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { addDays, fmtDate, fmtPeriod, inr, isoDate, isoMonth, num, toDate, today } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { Art } from '../ui/art';
import { Btn, Card, Col, EmptyState, IconBtn, Row, T, TextStyle } from '../ui/base';
import { Table } from '../ui/data';
import { Bind, Choices, Field, FormDialog, pickDate, Select, SelectField, useForm, type FormState, type Rule } from '../ui/form';
import { D, Ic, LineIcon } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { Menu, openDialog } from '../ui/overlay';
import { C, heroBg, R, shadow, usePhone } from '../ui/theme';
import { addText, SpeakButton } from '../ui/voice';
import { lastMonths } from './home';
import { amount, amountOf, ask, Fact, Filter, Filters, Frame, liveProperties, Load, openStored, options, Page, pickAndUpload, refreshCounts, required, selectedProperty, speak, t, useAddNow, write } from './ui';

/** Every kind has its own picture and colour, the same in the form and the list. */
const KINDS: Record<string, [icon: string, fg: string, bg: string]> = {
  REPAIR: ['handyman', '#9A4A12', C.peach], ELECTRICITY: ['bolt', C.warning, C.goldSoft], WATER: ['water_drop', C.info, C.infoSoft], SALARY: ['people_outline', C.primaryDark, C.primarySoft],
  CLEANING: ['cleaning_services', '#0F6B6B', '#DFF3F2'], SECURITY: ['shield', '#4B4794', '#ECEBFA'], TAX: ['account_balance', C.danger, C.dangerSoft], OTHER: ['category_outlined', C.neutral, C.neutralSoft],
};
const CATEGORIES = Object.keys(KINDS), kind = (c: string) => KINDS[c] ?? KINDS.OTHER;
const Pic = ({ of, size = 44 }: { of: string; size?: number }) => { const [icon, fg, bg] = kind(of); return <View style={{ width: size, height: size, borderRadius: size * 0.32, alignItems: 'center', justifyContent: 'center', backgroundColor: bg }}><Ic n={icon} size={size * 0.55} color={fg} /></View>; };
const sum = (l: Rec[]) => l.reduce((a, e) => a + num(e.amount), 0), dayName = (d: string) => (d === today() ? t.today : d === addDays(today(), -1) ? t.yesterday : fmtDate(d));

/** One month's expenses with bills, kind filter and total. */
export function ExpensesScreen() {
  const phone = usePhone(), [month, setMonth] = useState(isoMonth(new Date())), [category, setCategory] = useState<string | null>(null);
  const q = useLoad(async () => {
    const from = month + '-01', d = toDate(from);
    const [all, properties] = await Promise.all([
      rows(db.from('expenses').select('*,properties(name)').is('deleted_at', null).gte('expense_date', from).lt('expense_date', isoDate(new Date(d.getFullYear(), d.getMonth() + 1, 1))).order('expense_date', { ascending: false })), liveProperties(),
    ]);
    return { all, properties };
  }, 'expenses:' + month, { keep: true });
  const show = (m: string) => { setCategory(null); setMonth(m); };
  const edit = async (properties: Rec[], e?: Rec) => {
    const done = await openDialog<{ date?: string }>((close) => <ExpenseDialog e={e} properties={properties} close={close} remove={remove} />);
    if (!done) return;
    refreshCounts();
    if (done.date && !done.date.startsWith(month)) show(done.date.slice(0, 7)); else { setCategory(null); await q.reload(); } // the new one must be on the screen
  };
  const remove = async (e: Rec) => (await ask(t.removeExpenseConfirm, t.remove)) && (await write(() => api.delete('/expenses/' + e.id)));
  const ready = !!q.data?.properties.length;
  useAddNow(ready, () => edit(q.data!.properties));
  return (
    <Frame title={t.navExpenses} actions={<Btn icon="add" label={t.addExpense} disabled={!ready} onPress={() => void edit(q.data!.properties)} />}>
      <Load of={q}>
        {({ all, properties }) => {
          const list = all.filter((e) => !category || e.category === category), open = (e: Rec) => void edit(properties, e);
          return <Page gap={16}>{phone ? <PhoneExpenses {...{ all, list, month, show, category, setCategory, open }} many={properties.length > 1} /> : (
            <>
              <Filters>
                <Filter w={180} half><Select label={t.month} value={month} onChange={show} options={lastMonths(24).map((m) => ({ value: m, label: fmtPeriod(m) }))} /></Filter><Filter w={200} half><Select label={t.category} value={category} onChange={setCategory} options={[{ value: null, label: t.all }, ...options(CATEGORIES)]} /></Filter>
              </Filters>
              <Row><Fact label={t.total} value={inr(sum(list), true)} /></Row>
              {!list.length ? <EmptyState icon="account_balance_wallet_outlined" message={t.noExpenses} /> : (
                <Table phoneTitle={2} phoneTrailing={4} flex={[3, 4, 3, 4, 3, 4]} columns={[t.date, t.property, t.category, t.vendorOptional, t.amount, '']} numeric={[4]} rows={list.map((e) => [fmtDate(e.expense_date), e.properties?.name ?? '—', <Row key="k" gap={8}><Pic of={e.category} size={30} /><T>{t.enumLabel(e.category)}</T></Row>, e.vendor_name ?? '—', inr(e.amount, true), (
                  <Row key="a">{e.bill_key && <IconBtn n="attach_file" label={t.bill} onPress={() => openStored(e.bill_key)} />}<IconBtn n="edit_outlined" label={t.edit} onPress={() => open(e)} /><IconBtn n="delete_outline" label={t.remove} onPress={async () => { if (await remove(e)) await q.reload(); }} /></Row>
                )])} />
              )}
            </>
          )}</Page>;
        }}
      </Load>
    </Frame>
  );
}

type PhoneProps = { all: Rec[]; list: Rec[]; month: string; show: (m: string) => void; category: string | null; setCategory: (c: string | null) => void; open: (e: Rec) => void; many: boolean };
function PhoneExpenses({ all, list, month, show, category, setCategory, open, many }: PhoneProps) {
  const total = inr(sum(all)), kinds = CATEGORIES.map((c) => [c, sum(all.filter((e) => e.category === c))] as const).filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1]), days = [...new Set(list.map((e) => String(e.expense_date)))];
  const box = (c: string | null, label: string, v: number) => {
    const on = category === c;
    return (
      <Pressable key={c ?? ''} testID={'kind-' + (c ?? 'ALL')} role="button" aria-selected={on} aria-label={`${label} ${inr(v)}`} onPress={() => setCategory(c)} style={{ minWidth: 104, padding: 12, gap: 8, borderRadius: R.lg, borderWidth: 1.5, borderColor: on ? C.primary : C.border, backgroundColor: on ? C.primarySoft : C.surface }}>
        {c ? <Pic of={c} size={36} /> : <View style={{ width: 36, height: 36, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primary }}><Ic n="receipt_long_outlined" size={20} color="#fff" /></View>}
        <View><T s={13} c={C.textSecondary} max={1}>{label}</T><T s={16} w={600} lh={1.3}>{inr(v)}</T></View>
      </Pressable>
    );
  };
  return (
    <>
      <View style={{ borderRadius: R.xl, padding: 18, overflow: 'hidden', boxShadow: shadow.raised, ...heroBg }}>
        <TextStyle c="#fff">
          <Row between gap={8}>
            <T s={14} c={C.navyMuted} style={{ flexShrink: 1 }}>{t.moneySpent}</T>
            <Menu label={`${t.month}: ${fmtPeriod(month)}`} style={{ minHeight: 44, flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 14, borderRadius: 99, borderWidth: 1, borderColor: 'rgba(255,255,255,0.35)' }}
              items={lastMonths(24).map((m) => ({ label: fmtPeriod(m), on: m === month, onPress: () => show(m) }))}><T s={14}>{fmtPeriod(month)}</T><LineIcon d={D.chevronDown} size={14} stroke={2} color="#fff" /></Menu>
          </Row>
          <Row gap={8}><View style={{ flex: 1 }}><T testID="spent" s={34} w={600} lh={1.3} ls={-0.6}>{total}</T><T s={14} c={C.navyMuted}>{t.exCount(all.length)}</T></View>{total.length <= 10 && <Art pic="paid" size={92} style={{ marginBottom: -4 }} />}</Row>
        </TextStyle>
      </View>
      {kinds.length > 1 && <ScrollView horizontal showsHorizontalScrollIndicator={false} style={{ flexGrow: 0, marginHorizontal: -16 }} contentContainerStyle={{ gap: 10, paddingHorizontal: 16 }}>{box(null, t.all, sum(all))}{kinds.map(([c, v]) => box(c, t.enumLabel(c), v))}</ScrollView>}
      {!all.length && <EmptyState icon="receipt_long_outlined" message={t.exNone} />}
      {days.map((d) => {
        const of = list.filter((e) => e.expense_date === d);
        return (
          <Col key={d} gap={8}>
            <Row between gap={8}><T w={600} h>{dayName(d)}</T>{of.length > 1 && <T s={14} c={C.textSecondary}>{inr(sum(of))}</T>}</Row>
            <Card pad={0} style={{ overflow: 'hidden' }}>{of.map((e, i) => {
              const about = [e.vendor_name || e.note, many && e.properties?.name].filter(Boolean).join(' · ');
              return (
                <Row key={e.id} style={{ borderTopWidth: i ? 1 : 0, borderColor: C.divider, paddingRight: e.bill_key ? 4 : 14 }}>
                  <Pressable testID={'expense-' + e.id} role="button" aria-label={`${t.edit}: ${t.enumLabel(e.category)} ${inr(e.amount, true)}`} onPress={() => open(e)} style={({ pressed }) => ({ flex: 1, minWidth: 0, minHeight: 72, flexDirection: 'row', alignItems: 'center', gap: 12, paddingLeft: 14, paddingVertical: 12, opacity: pressed ? 0.7 : 1 })}>
                    <Pic of={e.category} /><Col flex><T s={15} w={600}>{t.enumLabel(e.category)}</T>{!!about && <T s={13} c={C.textSecondary} max={2}>{about}</T>}</Col><T s={16} w={600}>{inr(e.amount)}</T>
                  </Pressable>
                  {e.bill_key && <IconBtn n="attach_file" label={t.bill} color={C.primary} onPress={() => openStored(e.bill_key)} />}
                </Row>
              );
            })}</Card>
          </Col>
        );
      })}
    </>
  );
}

/** A question that is answered with a tap: its words, the answers and the mistake under them. */
function Question({ f, k, rule, label, children }: { f: FormState<any>; k: string; rule?: Rule; label?: string; children: ReactNode }) {
  return <Bind f={f} k={k} rule={rule}><>{label && <T s={14} w={500} c={f.err[k] ? C.danger : C.text} style={{ paddingLeft: 2, paddingBottom: 8 }}>{label}</T>}{children}{f.err[k] && <View testID="fieldError" aria-live="polite" style={{ flexDirection: 'row', gap: 6, paddingTop: 6 }}><Ic n="error_outline" size={18} color={C.danger} /><T s={13} w={500} c={C.danger}>{f.err[k]}</T></View>}</></Bind>;
}
function ExpenseDialog({ e, properties, close, remove }: { e?: Rec; properties: Rec[]; close: (v?: any) => void; remove: (e: Rec) => Promise<unknown> }) {
  const picked = properties.length === 1 ? properties[0].id : properties.find((p) => p.id === selectedProperty.id)?.id ?? null, yesterday = addDays(today(), -1);
  const f = useForm({ property: e?.property_id ?? picked, category: e?.category ?? null, amount: String(e?.amount ?? ''), date: e?.expense_date ?? today(), vendor: e?.vendor_name ?? '', note: e?.note ?? '', bill: e?.bill_key ?? null, billName: t.billAttached });
  const v = f.v, n = amountOf(v.amount), places = properties.map((p) => ({ value: p.id, label: p.name }));
  const save = async () => { const body = { propertyId: v.property, category: v.category, amount: n, expenseDate: v.date, vendorName: v.vendor, note: v.note, billKey: v.bill }; await (e ? api.put('/expenses/' + e.id, body) : api.post('/expenses', body)); return { date: v.date }; };
  const otherDay = async () => { const d = await pickDate({ value: v.date, first: addDays(today(), -3660), last: today() }); if (d) f.set({ date: d }); };
  const day = (id: string, label: string, on: boolean, tap: () => unknown) => <Pressable key={id} testID={'day-' + id} role="radio" aria-checked={on} aria-label={label} onPress={() => void tap()} style={{ flex: 1, minHeight: 52, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 6, borderWidth: 1.5, borderRadius: R.md, borderColor: on ? C.primary : C.fieldBorder, backgroundColor: on ? C.primarySoft : C.field }}><T s={14} w={on ? 600 : 400} c={on ? C.primaryDark : undefined} center max={2} lh={1.25}>{label}</T></Pressable>;
  const other = v.date !== today() && v.date !== yesterday;
  return (
    <FormDialog title={e ? t.editExpense : t.addExpense} close={close} f={f} save={save} saveLabel={num(n) > 0 ? `${t.save} ${inr(n, num(n) % 1 !== 0)}` : t.save}>
      <Field f={f} k="amount" label={t.exHowMuch} prefix="₹" big placeholder="0" inputMode="decimal" rule={amount()} />
      <Question f={f} k="category" label={t.exForWhat} rule={required}>
        <View role="radiogroup" aria-label={t.exForWhat} style={{ flexDirection: 'row', flexWrap: 'wrap', marginHorizontal: -4, rowGap: 8 }}>{CATEGORIES.map((c) => {
          const on = v.category === c;
          return (
            <View key={c} style={{ width: '25%', paddingHorizontal: 4 }}>
              <Pressable testID={'category-' + c} role="radio" aria-checked={on} aria-label={t.enumLabel(c)} onPress={() => f.set({ category: c })} style={{ flex: 1, minHeight: 92, alignItems: 'center', justifyContent: 'center', gap: 6, paddingVertical: 8, paddingHorizontal: 2, borderWidth: on ? 2 : 1.5, borderRadius: R.md, borderColor: on ? C.primary : C.border, backgroundColor: on ? C.primarySoft : C.surface }}>
                <Pic of={c} /><T s={12} w={on ? 600 : 500} c={on ? C.primaryDark : C.textLabel} center max={2} lh={1.2}>{t.enumLabel(c)}</T>
                {on && <View style={{ position: 'absolute', top: 4, right: 4 }}><Ic n="check_circle" size={18} color={C.primary} /></View>}
              </Pressable>
            </View>
          );
        })}</View>
      </Question>
      <Question f={f} k="date" label={t.exWhen}><Row gap={8} style={{ alignItems: 'stretch' }}>{day('today', t.today, v.date === today(), () => f.set({ date: today() }))}{day('yesterday', t.yesterday, v.date === yesterday, () => f.set({ date: yesterday }))}{day('other', other ? fmtDate(v.date) : t.otherDay, other, otherDay)}</Row></Question>
      {places.length > 1 && (places.length <= 4 ? <Question f={f} k="property" rule={required}><Choices label={t.property} value={v.property} options={places} onChange={(property) => f.set({ property })} /></Question> : <SelectField f={f} k="property" label={t.property} options={places} rule={required} />)}
      {v.bill ? (
        <Row gap={10} style={{ minHeight: 60, paddingLeft: 14, paddingRight: 6, borderRadius: R.md, backgroundColor: C.successSoft }}><Ic n="check_circle" size={24} color={C.success} /><Pressable role="button" aria-label={t.bill} onPress={() => void openStored(v.bill!)} style={{ flex: 1, minHeight: 44, justifyContent: 'center' }}><T w={600} c={C.success}>{t.billAttached}</T>{v.billName !== t.billAttached && <T s={13} c={C.textSecondary} max={1}>{v.billName}</T>}</Pressable><IconBtn n="close" label={t.remove} onPress={() => f.set({ bill: null })} /></Row>
      ) : (
        <Pressable testID="addBill" role="button" aria-label={t.exBill} onPress={async () => { const x = await pickAndUpload('expenses'); if (x) f.set({ bill: x.key, billName: x.name }); }} style={({ pressed }) => ({ minHeight: 64, flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 14, borderWidth: 1.5, borderStyle: 'dashed', borderRadius: R.md, borderColor: C.primaryMid, backgroundColor: pressed ? C.primarySoft : C.primaryTint })}><Ic n="photo_camera_outlined" size={26} color={C.primary} /><T w={600} c={C.primaryDark} style={{ flex: 1 }}>{t.exBill}</T></Pressable>
      )}
      <Field f={f} k="vendor" label={t.exPaidTo} />
      <Col gap={10}><Field f={f} k="note" label={t.noteOptional} /><SpeakButton words={t.voice} toText={speak} onText={(s) => f.set({ note: addText(f.v.note, s) })} /></Col>
      {e && <Btn kind="text" danger icon="delete_outline" label={t.remove} testID="removeExpense" style={{ alignSelf: 'flex-start' }} onPress={async () => { if (await remove(e)) close({}); }} />}
    </FormDialog>
  );
}
