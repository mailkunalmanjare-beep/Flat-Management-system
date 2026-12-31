// The owner's home page on a phone (P1-RPT-01/02): rent first, few words, one tap to act. Computers keep the page in home.tsx.
import React, { useState } from 'react';
import { Pressable, View } from 'react-native';
import { addDays, daysBetween, fmtDate, fmtPeriod, inr, isoMonth, monthName, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { db, row, rows } from '../core/session';
import { use } from '../core/store';
import { Card, Chip, Col, EmptyState, IconTile, Initials, Row, T, TextStyle } from '../ui/base';
import { Art, type ArtName } from '../ui/art';
import { MonthBars } from '../ui/data';
import { D, Ic, LineIcon } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { Menu } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, heroBg, R, shadow, type Tone } from '../ui/theme';
import { lastMonths, shortInr } from './home';
import { QuickRow } from './quick';
import { reminded, RemindedToday, TodoCard } from './todo';
import { BigContact, counts, flatLabel, Frame, Go, Load, Page, t, useOwner, type Message } from './ui';

const summary = (month: string, property: string | null) => row(db.rpc('dashboard_summary', { p_month: month, p_property: property }));

export function PhoneHome() {
  const { s, nav } = useOwner(), c = use(counts), [month, setMonth] = useState(isoMonth(new Date())), [property, setProperty] = useState<string | null>(null);
  const q = useLoad(() => summary(month, property), `phonehome:${month}:${property}`, { keep: true });
  const at = `p=${property ?? ''}`;
  return (
    <Frame title={t.hello((s.me?.name ?? '').split(' ')[0])}>
      <Load of={q}>
        {(d) => {
          if (d && num(d.flats) === 0 && !property) return <Page><EmptyState icon="apartment_outlined" message={t.homeNext} action={t.navProperties} onAction={() => nav.go('/properties')} /></Page>;
          const billed = num(d!.billed), pending = num(d!.pending), left = num(d!.collected) - num(d!.expenses), empty = num(d!.flats) - num(d!.occupied);
          const open = Object.values(d!.openComplaints ?? {}).reduce((a: number, b) => a + num(b), 0), part = billed > 0 ? Math.min(1, Math.max(0, (billed - pending) / billed)) : 0;
          const bars = (d!.byMonth as Rec[]).slice(-6);
          return (
            <Page gap={16}>
              <Menu label={`${t.property}: ${c.properties.find((p) => p.id === property)?.name ?? t.allProperties}`} style={{ minHeight: 44, flexDirection: 'row', alignItems: 'center', gap: 6 }}
                items={[{ label: t.allProperties, on: !property, onPress: () => setProperty(null) }, ...c.properties.map((p) => ({ label: p.name, on: p.id === property, onPress: () => setProperty(p.id) }))]}>
                <T s={17} w={600} max={1} style={{ flexShrink: 1 }}>{c.properties.find((p) => p.id === property)?.name ?? t.allProperties}</T><LineIcon d={D.chevronDown} size={18} stroke={2} />
              </Menu>
              <View style={{ borderRadius: R.xl, padding: 18, overflow: 'hidden', boxShadow: shadow.raised, ...heroBg }}>
                <View aria-hidden style={{ position: 'absolute', right: -70, top: -50, width: 230, height: 230, borderRadius: 115, borderWidth: 34, borderColor: 'rgba(255,255,255,0.06)' }} />
                <TextStyle c="#fff">
                  <Row between gap={8}>
                    <T s={14} c={C.navyMuted} style={{ flexShrink: 1 }}>{t.rentReceived}</T>
                    <Menu label={`${t.month}: ${fmtPeriod(month)}`} style={{ minHeight: 40, flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 14, borderRadius: 99, borderWidth: 1, borderColor: 'rgba(255,255,255,0.35)' }}
                      items={lastMonths(12).map((m) => ({ label: fmtPeriod(m), on: m === month, onPress: () => setMonth(m) }))}><T s={13}>{fmtPeriod(month)}</T><LineIcon d={D.chevronDown} size={14} stroke={2} color="#fff" /></Menu>
                  </Row>
                  <Row gap={8}><Pressable role="button" onPress={() => nav.go('/payments')} style={{ flex: 1 }}><T s={34} w={600} lh={1.3} ls={-0.6}>{inr(d!.collected)}</T></Pressable>{inr(d!.collected).length <= 10 && <Art pic="keys" size={104} style={{ marginVertical: -6 }} />}</Row>
                  <View aria-hidden style={{ height: 8, borderRadius: 4, backgroundColor: 'rgba(255,255,255,0.22)', marginVertical: 12 }}><View testID="part" style={{ height: 8, borderRadius: 4, width: `${Math.round(part * 100)}%`, backgroundColor: C.gold }} /></View>
                  <Pressable role="button" onPress={() => nav.go('/invoices')} style={{ minHeight: 32, flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', justifyContent: 'space-between' }}><T s={14} c={C.navyMuted}>{t.stillToCome}</T><T s={17} w={600}>{inr(pending)}</T></Pressable>
                </TextStyle>
              </View>
              <QuickRow nav={nav} />
              <TodoCard d={d!} at={at} />
              <Row gap={12} style={{ alignItems: 'stretch' }}>
                <Cell art="home" bg={C.primarySoft} label={t.emptyRooms} value={String(empty)} after={t.ofTotal(d!.flats)} onPress={() => nav.push('/flats?show=empty')} />
                <Cell art="complaints" bg={C.infoSoft} label={t.navComplaints} value={String(open)} after={t.openWord} onPress={() => nav.push('/complaints')} />
              </Row>
              <Row gap={12} style={{ alignItems: 'stretch' }}>
                <Cell art="paid" bg={C.peach} label={t.moneySpent} value={inr(d!.expenses)} onPress={() => nav.push('/expenses')} />
                <Cell art="received" bg={C.goldSoft} label={t.leftWithYou} value={inr(left)} color={left < 0 ? C.danger : C.success} onPress={() => nav.push('/reports')} />
              </Row>
              <Card pad={0}>
                <Go icon="event_outlined" label={t.leasesSoon} value={String(num(d!.leasesEnding30))} onPress={() => nav.push('/leases-ending?' + at)} />
                <View style={{ height: 1, backgroundColor: C.divider }} />
                <Go icon="bar_chart_outlined" label={t.lastSixMonths} onPress={() => nav.push(`/collection?m=${month}&${at}`)} />
                {bars.length > 0 && <View style={{ paddingHorizontal: 14, paddingBottom: 14 }}><MonthBars height={170} labels={bars.map((m) => monthName(m.month))} values={bars.map((m) => num(m.collected))} format={inr} bubble={shortInr} /></View>}
              </Card>
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
/** One fact: a picture, what it is, how much. */
function Cell({ art, bg, label, value, after, color, onPress }: { art: ArtName; bg: string; label: string; value: string; after?: string; color?: string; onPress: () => void }) {
  return (
    <Pressable role="button" onPress={onPress} style={({ pressed }) => ({ flex: 1, minWidth: 0, padding: 14, borderRadius: R.card, backgroundColor: bg, opacity: pressed ? 0.8 : 1 })}>
      <Row between top><Art pic={art} size={58} /><Ic n="chevron_right" size={22} color={C.textSecondary} /></Row>
      <T s={14} c={C.textLabel} style={{ marginTop: 8 }}>{label}</T>
      <Row wrap gap={5}><T s={20} w={600} lh={1.3} c={color}>{value}</T>{after && <T s={13} c={C.textSecondary}>{after}</T>}</Row>
    </Pressable>
  );
}
/** One person: who, where, how much or when, and two large buttons to reach them. */
function Person({ name, phone, flat, big, chip, tone, message, onContact, done, onPress }: { onContact?: () => void; done?: boolean; name: string; phone?: string | null; flat: string; big: string; chip: string; tone: Tone; message: Message; onPress: () => void }) {
  return (
    <Card gap={12}>
      <Pressable role="button" onPress={onPress} style={{ gap: 12 }}>
        <Row gap={12}><Initials name={name || '?'} size={42} /><Col flex><T w={600}>{name || '—'}</T><T s={13} c={C.textMuted}>{t.flatNo(flat)}</T></Col><Ic n="chevron_right" color={C.textMuted} /></Row>
        <Row between wrap gap={8}><T s={22} w={600} lh={1.3}>{big}</T><Chip label={chip} t={tone} /></Row>
      </Pressable>
      {done && <RemindedToday />}
      {phone ? <BigContact phone={phone} name={name} message={message} onContact={onContact} /> : <T s={13} c={C.textMuted}>{t.noMobile}</T>}
    </Card>
  );
}

export function LateScreen() {
  const { nav } = useOwner(), p = usePage().query.p || null, seen = use(reminded);
  const q = useLoad(() => { let v = db.from('v_defaulters').select(); if (p) v = v.eq('property_id', p); return rows(v.order('amount', { ascending: false })); }, `late:${p}`, { keep: true });
  return (
    <Frame title={t.lateRent}>
      <Load of={q}>
        {(all) => (
          <Page gap={12} max={640}>
            {!all.length && <EmptyState icon="check" message={t.nobodyLate} />}
            {all.length > 0 && <View><T s={14} c={C.textMuted}>{t.peopleToPay(all.length)}</T><T s={30} w={600} lh={1.3}>{inr(all.reduce((a, x) => a + num(x.amount), 0))}</T></View>}
            {all.map((x) => <Person key={x.flat_id} name={x.occupant_name ?? ''} phone={x.occupant_phone} flat={x.flat_number} big={inr(x.amount)} chip={t.daysLate(x.days_overdue)} tone="danger" done={seen.has(x.flat_id)} onContact={() => reminded.add(x.flat_id)} message={(m) => m.overdueMessage(x.occupant_name ?? '', inr(x.amount), x.flat_number)} onPress={() => nav.push('/flats/' + x.flat_id)} />)}
          </Page>
        )}
      </Load>
    </Frame>
  );
}

export function LeasesEndingScreen() {
  const { nav } = useOwner(), p = usePage().query.p || null;
  // P1-OCC-08: flagged at 60 / 30 / 7 days
  const q = useLoad(async () => (await rows(db.from('leases').select('id,flat_id,end_date,occupants(name,phone),flats!inner(number,property_id,blocks(name))').eq('status', 'ACTIVE').is('deleted_at', null).gte('end_date', today()).lte('end_date', addDays(today(), 60)).order('end_date'))).filter((l) => !p || l.flats.property_id === p), `leasesending:${p}`);
  const list = (title: string, all: Rec[]) => all.length > 0 && (
    <Col gap={12}>
      <T w={600} h>{title}</T>
      {all.map((l) => { const n = daysBetween(today(), l.end_date), name = l.occupants?.name ?? '', flat = flatLabel(l.flats); return <Person key={l.id} name={name} phone={l.occupants?.phone} flat={flat} big={fmtDate(l.end_date)} chip={t.daysLeft(n)} tone={n <= 7 ? 'danger' : n <= 30 ? 'warning' : 'neutral'} message={(m) => m.leaseEndMessage(name, flat, fmtDate(l.end_date))} onPress={() => nav.push('/flats/' + l.flat_id)} />; })}
    </Col>
  );
  return (
    <Frame title={t.leasesSoon}>
      <Load of={q}>
        {(all) => { const soon = (l: Rec) => daysBetween(today(), l.end_date) <= 30; return <Page max={640}>{!all.length && <EmptyState icon="event_outlined" message={t.noLeasesSoon} />}{list(t.inThirtyDays, all.filter(soon))}{list(t.laterLeases, all.filter((l) => !soon(l)))}</Page>; }}
      </Load>
    </Frame>
  );
}

export function CollectionScreen() {
  const { query } = usePage(), p = query.p || null, month = lastMonths(12).find((m) => m === query.m) ?? isoMonth(new Date());
  const q = useLoad(() => summary(month, p), `collection:${month}:${p}`, { keep: true });
  const line = (k: string, v: string) => <Row between wrap gap={8}><T c={C.textSecondary}>{k}</T><T s={17} w={600}>{v}</T></Row>;
  return (
    <Frame title={t.lastSixMonths}>
      <Load of={q}>
        {(d) => { const bars = (d!.byMonth as Rec[]).slice(-6); return (
          <Page max={640}>
            <Card gap={16}><T w={600} h>{t.rentReceived}</T><MonthBars height={230} labels={bars.map((m) => monthName(m.month))} values={bars.map((m) => num(m.collected))} format={inr} bubble={shortInr} /></Card>
            <Card gap={10}><T w={600} h>{fmtPeriod(month)}</T>{line(t.totalBills, inr(d!.billed))}{line(t.rentReceived, inr(d!.collected))}{line(t.stillToCome, inr(d!.pending))}</Card>
          </Page>
        ); }}
      </Load>
    </Frame>
  );
}
