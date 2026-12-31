// Ports of admin_web/lib/screens/{home_screen,more_screen}.dart. P1-RPT-01/02: one `dashboard_summary` call, top defaulters, leases ending within 60 days.
import React, { useState } from 'react';
import { View, useWindowDimensions } from 'react-native';
import { addDays, daysBetween, fmtDate, fmtPeriod, inr, isoMonth, monthName, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { db, row, rows } from '../core/session';
import { use } from '../core/store';
import { Card, Chip, Col, EmptyState, H2, Initials, Row, T, Tile } from '../ui/base';
import { Kpi, KpiGrid, MonthBars } from '../ui/data';
import { Select } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { Split } from '../ui/shell';
import { LanguagePicker } from '../ui/language';
import { C, usePhone } from '../ui/theme';
import { PhoneHome } from './home_phone';
import { reminded, TodoCard } from './todo';
import { ContactButtons, counts, ExtrasTile, Filter, Filters, flatLabel, Frame, help, Load, Page, t, useOwner } from './ui';

/** ₹12.8L: an amount that fits above a thin bar. */
export const shortInr = (v: number) => { const [d, u] = v >= 1e7 ? [1e7, 'Cr'] : v >= 1e5 ? [1e5, 'L'] : v >= 1e3 ? [1e3, 'K'] : [1, '']; const n = v / d; return '₹' + (n >= 100 || d === 1 ? n.toFixed(0) : n.toFixed(1).replace(/\.0$/, '')) + u; };
/** This month and the `n - 1` before it, newest first. */
export const lastMonths = (n: number) => Array.from({ length: n }, (_, i) => { const d = new Date(); return isoMonth(new Date(d.getFullYear(), d.getMonth() - i, 1)); });

export const HomeScreen = () => (usePhone() ? <PhoneHome /> : <WideHome />);
function WideHome() {
  const { s, nav } = useOwner(), wide = useWindowDimensions().width >= 1024, [month, setMonth] = useState(isoMonth(new Date())), [property, setProperty] = useState<string | null>(null);
  const q = useLoad(async () => {
    let top = db.from('v_defaulters').select();
    if (property) top = top.eq('property_id', property);
    const [sum, defaulters, properties, leases] = await Promise.all([
      row(db.rpc('dashboard_summary', { p_month: month, p_property: property })), rows(top.order('amount', { ascending: false }).limit(5)), rows(db.from('properties').select('id,name').is('deleted_at', null).order('name')),
      // P1-OCC-08: flagged at 60 / 30 / 7 days
      rows(db.from('leases').select('id,flat_id,end_date,occupants(name,phone),flats!inner(number,property_id,blocks(name))').eq('status', 'ACTIVE').is('deleted_at', null).gte('end_date', today()).lte('end_date', addDays(today(), 60)).order('end_date')),
    ]);
    return { s: sum!, defaulters, properties, ending: leases.filter((l) => !property || l.flats.property_id === property) };
  }, `dashboard:${month}:${property}`, { keep: true });
  return (
    <Frame title={t.welcome(s.me?.name ?? '')} wide>
      <Load of={q}>
        {(d) => {
          const flats = num(d.s.flats), occupied = num(d.s.occupied), collected = num(d.s.collected), expenses = num(d.s.expenses), open = Object.values(d.s.openComplaints ?? {}).reduce((a: number, b) => a + num(b), 0);
          const bars = (d.s.byMonth as Rec[]);
          return (
            <Page>
              <Filters>
                <Filter w={240}><Select label={t.property} value={property} onChange={setProperty} options={[{ value: null, label: t.allProperties }, ...d.properties.map((p) => ({ value: p.id, label: p.name }))]} /></Filter>
                <Filter w={180}><Select label={t.month} value={month} onChange={setMonth} options={lastMonths(12).map((m) => ({ value: m, label: fmtPeriod(m) }))} /></Filter>
              </Filters>
              {flats > 0 && <TodoCard d={d.s} at={`p=${property ?? ''}`} />}
              <KpiGrid>
                <Kpi large hero art="keys" label={t.kpiCollected} value={inr(collected)} caption={t.kpiBilled(inr(d.s.billed))} onPress={() => nav.go('/payments')} />
                <Kpi large label={t.kpiPending} value={inr(d.s.pending)} onPress={() => nav.go('/invoices')} />
                <Kpi large label={t.kpiOverdue} value={inr(d.s.overdue)} danger={num(d.s.overdue) > 0} caption={t.kpiOverdueFlats(d.s.overdueFlats)} onPress={() => nav.push('/reports?r=dues')} />
                <Kpi large label={t.kpiOccupancy} value={flats === 0 ? '—' : `${Math.round((occupied * 100) / flats)}%`} caption={t.kpiOccupancyCaption(occupied, flats, num(d.s.properties))} onPress={() => nav.go('/properties')} />
                <Kpi large label={t.kpiExpenses} value={inr(expenses)} onPress={() => nav.push('/expenses')} />
                <Kpi large label={t.kpiNet} value={inr(collected - expenses)} danger={collected < expenses} />
                <Kpi large label={t.kpiComplaints} value={String(open)} onPress={() => nav.go('/complaints')} />
                <Kpi large label={t.kpiLeasesEnding} value={String(d.s.leasesEnding30)} onPress={() => nav.push('/occupants')} />
              </KpiGrid>
              <Split flex={[2, 1]} wide={wide} gap={16} top>
                <Card gap={16}><H2>{t.collectionByMonth}</H2><MonthBars height={280} labels={bars.map((m) => monthName(m.month))} values={bars.map((m) => num(m.collected))} format={inr} /></Card>
                <Card gap={4}>
                  <H2>{t.topOverdue}</H2>
                  {!d.defaulters.length && <View style={{ padding: 16 }}><T>{t.noOverdue}</T></View>}
                  {d.defaulters.map((x) => <ExtrasTile key={x.flat_id} icon="door_front_door_outlined" title={`${x.flat_number} · ${x.occupant_name ?? '—'}`} sub={t.daysOverdue(x.days_overdue)} onPress={() => nav.push('/flats/' + x.flat_id)}
                    extras={<><ContactButtons name={x.occupant_name ?? ''} phone={x.occupant_phone} onContact={() => reminded.add(x.flat_id)} message={(m) => m.overdueMessage(x.occupant_name ?? '', inr(x.amount), x.flat_number)} /><T c={C.danger} w={600}>{inr(x.amount)}</T></>} />)}
                </Card>
              </Split>
              {d.ending.length > 0 && (
                <Card gap={4}>
                  <H2>{t.leasesEndingSoon}</H2>
                  {d.ending.map((l) => {
                    const days = daysBetween(today(), l.end_date), flat = flatLabel(l.flats);
                    return <ExtrasTile key={l.id} icon="event_outlined" title={`${flat} · ${l.occupants?.name ?? '—'}`} sub={fmtDate(l.end_date)} onPress={() => nav.push('/flats/' + l.flat_id)}
                      extras={<><ContactButtons name={l.occupants?.name ?? ''} phone={l.occupants?.phone} message={(m) => m.leaseEndMessage(l.occupants?.name ?? '', flat, fmtDate(l.end_date))} /><Chip label={t.daysLeft(days)} t={days <= 7 ? 'danger' : days <= 30 ? 'warning' : 'neutral'} /></>} />;
                  })}
                </Card>
              )}
              {flats === 0 && <EmptyState icon="apartment_outlined" message={t.homeNext} action={t.navProperties} onAction={() => nav.go('/properties')} />}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}

/** MOB-03: the "More" tab on phones: every page that has no tab of its own. */
export function MoreScreen() {
  const { s, nav } = useOwner(), c = use(counts), me = s.me;
  const line = (icon: string, label: string, to: string | (() => unknown), n = 0) => (
    <Tile key={label} pad={16} icon={icon} title={label} onPress={typeof to === 'string' ? () => nav.push(to) : to}
      trail={<Row gap={8}>{n > 0 && <View style={{ minWidth: 20, borderRadius: 10, paddingHorizontal: 6, alignItems: 'center', backgroundColor: C.primary }}><T s={12} w={600} c="#fff">{n}</T></View>}{typeof to === 'string' && <Ic n="chevron_right" size={22} color={C.textMuted} />}</Row>} />
  );
  return (
    <Frame title={t.moreActions}>
      <Page gap={12}>
        <Card pad={16}><Row gap={14}><Initials name={me?.name ?? '?'} size={44} /><Col flex><T w={500}>{me?.name ?? ''}</T>{[me?.organization?.name, me?.email].map((x) => x && <T key={x} s={13} c={C.textMuted} max={1}>{x}</T>)}</Col></Row></Card>
        <Card pad={16} gap={10}><Row gap={12}><Ic n="translate" size={22} color={C.primary} /><T>{t.language}</T></Row><LanguagePicker /></Card>
        <Card pad={0}>{[line('build_outlined', t.navComplaints, '/complaints', c.complaints), line('people_outline', t.navOccupants, '/occupants'), line('bolt', t.navMeters, '/meters'), line('person_add_alt', t.inviteTenant, '/residents'), line('badge_outlined', t.navCaretakers, '/caretakers'), line('campaign_outlined', t.navNotices, '/notices'), line('account_balance_wallet_outlined', t.navExpenses, '/expenses'), line('bar_chart_outlined', t.navReports, '/reports')]}</Card>
        <Card pad={0}>{[line('local_police_outlined', t.policeVerification, '/police', c.police), line('description_outlined', t.rentAgreement, '/agreements', c.agreements)]}</Card>
        <Card pad={0}>{[line('settings_outlined', t.navSettings, '/settings'), line('lock_outline', t.security, '/security'), line('help_outline', t.navHelp, help), line('logout', t.signOut, s.signOut)]}</Card>
      </Page>
    </Frame>
  );
}
