// P1-RPT-03..05: reports as pictures first, the entries under them; the same data as PDF / Excel.
import React, { useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { fmtDate, fmtPeriod, inr, isoMonth, monthName, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { MIME, saveBytes } from '../device';
import { Btn, Card, CardHeader, ChoiceChip, Col, EmptyState, Row, T } from '../ui/base';
import { Kpi, KpiGrid, Table } from '../ui/data';
import { DateInput, Select } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { usePage } from '../ui/routes';
import { C, usePhone } from '../ui/theme';
import { allFlats, Filter, Filters, flatOptions, Frame, liveProperties, Load, Page, Section, t } from './ui';

const REPORTS = ['overview', 'collection', 'dues', 'expenses', 'income-expense', 'ledger'];
const SPENT = '#D98A00'; // checked against the blue for colour-blind readers
type Cells = unknown[][];
type Pair = [label: string, value: number];
/** Amounts added up per value of column `key`, largest first. Kinds that were fully reversed are left out. */
export function sums(rows: Cells, key: number | ((r: unknown[]) => string), amount: number): Pair[] {
  const m = new Map<string, number>();
  for (const r of rows) { const k = typeof key === 'number' ? String(r[key]) : key(r); m.set(k, (m.get(k) ?? 0) + Math.round(num(r[amount]) * 100)); } // paise, so sums stay exact
  return [...m].map(([k, v]): Pair => [k, v / 100]).filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1]);
}
export const byFlat = (dues: Cells) => sums(dues, (r) => [r[0], r[1]].filter(Boolean).join(' · '), 6);
const total = (rows: Cells, i: number) => rows.reduce((s, r) => s + Math.round(num(r[i]) * 100), 0) / 100;

/** One bar per line: its name, its amount, and how large it is beside the others. */
function Bars({ list, color = C.primary, most = 8 }: { list: Pair[]; color?: string; most?: number }) {
  const max = list[0]?.[1] ?? 0;
  return (
    <Col gap={14}>
      {list.slice(0, most).map(([label, v]) => (
        <Col key={label} gap={6}>
          <Row gap={10}><View style={{ flex: 1 }}><T max={1}>{label}</T></View><T w={600} num>{inr(v)}</T></Row>
          <View style={{ height: 10, borderRadius: 5, backgroundColor: C.neutralSoft }}><View style={{ height: 10, width: `${Math.max(2, (100 * v) / max)}%`, borderRadius: 5, backgroundColor: color }} /></View>
        </Col>
      ))}
      {list.length > most && <T s={13} c={C.textMuted}>{t.andMore(list.length - most)}</T>}
    </Col>
  );
}
const Key = ({ color, label, value }: { color: string; label: string; value: string }) => <Row gap={8}><View style={{ width: 12, height: 12, borderRadius: 4, backgroundColor: color }} /><View><T s={12} c={C.textMuted}>{label}</T><T w={600} num>{value}</T></View></Row>;
/** Received beside spent for every month. Tap a month (or point at it) to read its amounts. */
function Months({ rows }: { rows: Cells }) {
  const phone = usePhone(), [picked, pick] = useState<string | null>(null), H = 150;
  // ponytail: the newest 12 months fit; a longer period is in the table
  const list = rows.slice(-12), at = list.find((r) => r[0] === picked) ?? list[list.length - 1], max = Math.max(1, ...list.flatMap((r) => [num(r[1]), num(r[2])]));
  if (!at) return null;
  const bar = (v: number, color: string) => <View style={{ flex: 1, maxWidth: 22, height: v > 0 ? Math.max(3, (H * v) / max) : 0, backgroundColor: color, borderTopLeftRadius: 4, borderTopRightRadius: 4 }} />;
  return (
    <Col gap={14}>
      <Col gap={8}><T w={600}>{fmtPeriod(String(at[0]))}</T><Row wrap style={{ columnGap: 22, rowGap: 10 }}><Key color={C.primary} label={t.rentReceived} value={inr(at[1])} /><Key color={SPENT} label={t.moneySpent} value={inr(at[2])} /><View><T s={12} c={C.textMuted}>{t.leftWithYou}</T><T w={600} num c={num(at[3]) < 0 ? C.danger : undefined}>{inr(at[3])}</T></View></Row></Col>
      <View style={{ flexDirection: 'row' }}>
        {list.map((r, i) => {
          const m = String(r[0]), on = r === at;
          return (
            <Pressable key={m} testID={'month-' + m} role="button" aria-selected={on} aria-label={`${fmtPeriod(m)}: ${t.rentReceived} ${inr(r[1])}, ${t.moneySpent} ${inr(r[2])}`} onPress={() => pick(m)} onHoverIn={() => pick(m)} style={{ flex: 1, alignItems: 'center', borderRadius: 8, paddingTop: 8, backgroundColor: on ? C.primaryTint : undefined }}>
              <View style={{ height: H, width: '100%', paddingHorizontal: phone ? 2 : 8, flexDirection: 'row', gap: 2, alignItems: 'flex-end', justifyContent: 'center', borderBottomWidth: 1, borderColor: C.hatch }}>{bar(num(r[1]), C.primary)}{bar(num(r[2]), SPENT)}</View>
              <T s={11} max={1} w={on ? 600 : 400} c={on ? C.text : C.textMuted} style={{ paddingVertical: 6 }}>{phone && list.length > 6 && (list.length - 1 - i) % 2 ? ' ' : monthName(m)}</T>
            </Pressable>
          );
        })}
      </View>
      {list.length > 1 && <T s={12} c={C.textMuted}>{t.tapMonth}</T>}
    </Col>
  );
}
/** How many flats are full and how many are empty. */
function FullEmpty({ flats }: { flats: Rec[] }) {
  const full = flats.filter((f) => f.status === 'OCCUPIED').length, empty = flats.length - full;
  return (
    <Col gap={12}>
      <View style={{ flexDirection: 'row', gap: 2, height: 28 }}>{full > 0 && <View style={{ flex: full, borderRadius: 4, backgroundColor: C.primary }} />}{empty > 0 && <View style={{ flex: empty, borderRadius: 4, backgroundColor: C.primaryMuted }} />}</View>
      <Row gap={24}><Key color={C.primary} label={t.fullFlats} value={String(full)} /><Key color={C.primaryMuted} label={t.emptyFlat} value={String(empty)} /></Row>
    </Col>
  );
}
const Picture = ({ title, more, children }: { title: string; more?: () => void; children: ReactNode }) => <Card gap={16}><CardHeader title={title} trailing={more && <Btn kind="text" small label={t.seeAll} onPress={more} />} />{children}</Card>;
const kinds = (list: Pair[]) => list.map(([k, v]): Pair => [t.enumLabel(k), v]);

/** The picture above the entries of one report. */
function Top({ name, rows }: { name: string; rows: Cells }) {
  if (name === 'collection') return <><KpiGrid><Kpi hero label={t.rentReceived} value={inr(total(rows, 5))} /></KpiGrid><Picture title={t.howTheyPaid}><Bars list={kinds(sums(rows, 4, 5))} /></Picture></>;
  if (name === 'dues') return <><KpiGrid><Kpi hero label={t.stillToCome} value={inr(total(rows, 6))} /></KpiGrid><Picture title={t.whoHasToPay}><Bars list={byFlat(rows)} color={C.danger} most={10} /></Picture></>;
  if (name === 'expenses') return <><KpiGrid><Kpi hero label={t.moneySpent} value={inr(total(rows, 2))} /></KpiGrid><Picture title={t.spentOnWhat}><Bars list={kinds(sums(rows, 0, 2))} color={SPENT} /></Picture></>;
  if (name === 'income-expense') return <Picture title={t.receivedAndSpent}><Months rows={rows} /></Picture>;
  return <KpiGrid><Kpi label={t.reportColumn('Charged')} value={inr(total(rows, 3))} /><Kpi label={t.paid} value={inr(total(rows, 4))} positive /><Kpi label={t.balance} value={inr(rows[rows.length - 1][5])} danger={num(rows[rows.length - 1][5]) > 0} /></KpiGrid>;
}

const PERIODS = [1, 3, 6, 12];
function Overview({ property, flats, open }: { property: string | null; flats: Rec[]; open: (name: string, from: string) => void }) {
  const phone = usePhone(), [months, setMonths] = useState(6), see = (name: string) => () => open(name, from), now = new Date(), from = isoMonth(new Date(now.getFullYear(), now.getMonth() - months + 1, 1)) + '-01';
  const q = useLoad(async () => {
    const [money, spent, paid, dues] = await Promise.all(['income-expense', 'expenses', 'collection', 'dues'].map(async (n) => (await api.get('/reports/' + n, { from, to: today(), ...(property ? { propertyId: property } : {}) })).rows as Cells));
    return { money, spent, paid, dues };
  }, `overview:${from}:${property}`, { keep: true });
  const mine = property ? flats.filter((f) => f.property_id === property) : flats, pair = (a: ReactNode, b: ReactNode) => <View style={{ flexDirection: phone ? 'column' : 'row', gap: 16 }}><View style={{ flex: phone ? undefined : 1 }}>{a}</View><View style={{ flex: phone ? undefined : 1 }}>{b}</View></View>;
  const none = <T c={C.textMuted}>{t.noReportRows}</T>;
  return (
    <>
      <Row wrap gap={8}>{PERIODS.map((n) => <ChoiceChip key={n} testID={'period-' + n} label={n === 1 ? t.thisMonth : t.lastMonths(n)} on={months === n} onPress={() => setMonths(n)} />)}</Row>
      <Load of={q}>
        {({ money, spent, paid, dues }) => {
          const got = total(money, 1), out = total(money, 2);
          const tiles = [<Kpi key="got" hero label={t.rentReceived} value={inr(got)} />, <Kpi key="out" label={t.moneySpent} value={inr(out)} />, <Kpi key="left" label={t.leftWithYou} value={inr(got - out)} positive={got > out} danger={got < out} />, <Kpi key="due" label={t.stillToCome} value={inr(total(dues, 6))} danger={dues.length > 0} />];
          return (
            <Col gap={16}>
              {phone ? <KpiGrid>{tiles}</KpiGrid> : <View style={{ flexDirection: 'row', gap: 16 }}>{tiles}</View>}
              <Picture title={t.receivedAndSpent} more={see('income-expense')}><Months rows={money} /></Picture>
              {pair(<Picture title={t.whoHasToPay} more={dues.length ? see('dues') : undefined}>{dues.length ? <Bars list={byFlat(dues)} color={C.danger} most={5} /> : <T c={C.success} w={500}>{t.nobodyOwes}</T>}</Picture>,
                <Picture title={t.spentOnWhat} more={spent.length ? see('expenses') : undefined}>{spent.length ? <Bars list={kinds(sums(spent, 0, 2))} color={SPENT} most={5} /> : none}</Picture>)}
              {pair(<Picture title={t.howTheyPaid} more={paid.length ? see('collection') : undefined}>{paid.length ? <Bars list={kinds(sums(paid, 4, 5))} /> : none}</Picture>,
                mine.length > 0 && <Picture title={t.navFlats}><FullEmpty flats={mine} /></Picture>)}
            </Col>
          );
        }}
      </Load>
    </>
  );
}

/** Pick a report, see it as a picture and as entries, export the same data. */
export function ReportsScreen() {
  const { query } = usePage(), [name, setName] = useState(REPORTS.find((r) => r === query.r) ?? 'overview'), [from, setFrom] = useState(today().slice(0, 8) + '01'), [to, setTo] = useState(today()), [property, setProperty] = useState<string | null>(null), [flat, setFlat] = useState<string | null>(null);
  const overview = name === 'overview', ledger = name === 'ledger', ready = !overview && !(ledger && !flat), params: Rec = { from, to, ...(ledger ? (flat ? { flatId: flat } : {}) : property ? { propertyId: property } : {}) };
  const lists = useLoad(async () => { const [properties, flats] = await Promise.all([liveProperties(), allFlats()]); return { properties, flats }; }, 'reportLists', { keep: true });
  // the name comes back with the rows: while the next report loads, the old rows are still drawn as what they are
  const q = useLoad(async () => ({ name, r: ready ? await api.get('/reports/' + name, params) : null }), `report:${name}:${JSON.stringify(params)}`, { keep: true });
  const save = async (format: 'xlsx' | 'pdf') => saveBytes(`${name}-${from}-${to}.${format}`, await api.getBytes('/reports/' + name, { ...params, format }), MIME[format], false);
  const word = (v: unknown, money: boolean) => { const s = String(v ?? ''); return v == null ? '' : money ? inr(v, true) : /^\d{4}-\d{2}-\d{2}$/.test(s) ? fmtDate(s) : /^\d{4}-\d{2}$/.test(s) ? fmtPeriod(s) : t.enumLabel(s); };
  return (
    <Frame title={t.navReports} actions={ready && <><Btn kind="outlined" icon="table_view_outlined" label={t.exportExcel} onPress={() => save('xlsx')} /><Btn kind="outlined" icon="picture_as_pdf_outlined" label={t.exportPdf} onPress={() => save('pdf')} /></>}>
      <Load of={lists}>
        {({ properties, flats }) => {
          const where = <Select label={t.property} value={property} onChange={setProperty} options={[{ value: null, label: t.allProperties }, ...properties.map((p) => ({ value: p.id, label: p.name }))]} />;
          return (
            <Page>
              <Row wrap gap={8}>{REPORTS.map((r) => <ChoiceChip key={r} label={t.reportName(r.replaceAll('-', '_'))} on={name === r} onPress={() => setName(r)} />)}</Row>
              {overview ? <>{properties.length > 1 && <Filters><Filter w={260}>{where}</Filter></Filters>}<Overview property={property} flats={flats} open={(n, since) => { setName(n); setFrom(since); setTo(today()); }} /></> : (
                <>
                  <Filters>
                    <Filter w={180} half><DateInput label={t.from} value={from} last={to} onChange={(v) => v && setFrom(v)} /></Filter><Filter w={180} half><DateInput label={t.to} value={to} first={from} onChange={(v) => v && setTo(v)} /></Filter>
                    {ledger ? <Filter w={300}><Select label={t.flat} value={flat} onChange={setFlat} options={flatOptions(flats) as { value: string | null; label: string }[]} /></Filter> : <Filter w={220}>{where}</Filter>}
                  </Filters>
                  <Load of={q}>
                    {({ name: shown, r }) => !r ? <EmptyState icon="door_front_door_outlined" message={t.chooseFlatForLedger} /> : !r.rows.length ? <EmptyState icon="bar_chart_outlined" message={t.noReportRows} /> : (
                      <Col gap={16}>
                        <Top name={shown} rows={r.rows} /><Section title={t.allEntries} />
                        <Table columns={r.columns.map(t.reportColumn)} numeric={r.moneyColumns ?? []} rows={(r.rows as Cells).map((x) => x.map((v, i) => word(v, (r.moneyColumns ?? []).includes(i))))} />
                      </Col>
                    )}
                  </Load>
                </>
              )}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
