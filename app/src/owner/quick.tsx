// P1-UX-03: the few things an owner does every day, one tap away: round buttons on Home and the + in the middle of the tabs.
import React from 'react';
import { Pressable } from 'react-native';
import type { Nav } from '../core/nav';
import t from '../l10n/owner';
import { RoundButtons, Row, T } from '../ui/base';
import { Ic } from '../ui/icons';
import { Dialog, openLayer } from '../ui/overlay';
import { C, R } from '../ui/theme';

const jobs = (): [icon: string, label: string, to: string][] => [
  ['payments_outlined', t.ckTakeMoney, '/flats?show=due'], ['person_add_alt', t.addTenant, '/flats?show=empty'], ['bolt', t.ckReadMeter, '/meters'], ['receipt_long_outlined', t.addExpense, '/expenses?add=1'],
  ['build_outlined', t.newComplaint, '/complaints?add=1'], ['campaign_outlined', t.newNotice, '/notices?add=1'],
];
/** Four round buttons under the rent card. */
export const QuickRow = ({ nav }: { nav: Nav }) => <RoundButtons items={jobs().slice(0, 4).map(([icon, label, to]) => ({ icon, label, onPress: () => nav.push(to) }))} />;
/** The +: the same and two more, on every page. */
export const openQuick = (nav: Nav) => openLayer<void>((close) => (
  <Dialog small title={t.quickTitle} close={() => close()} actions={[{ label: t.cancel, kind: 'text', onPress: () => close() }]}>
    <Row wrap gap={10}>{jobs().map(([icon, label, to], i) => (
      <Pressable key={to} testID={'plus-' + i} role="button" aria-label={label} onPress={() => { close(); nav.push(to); }} style={({ pressed }) => ({ flexGrow: 1, flexBasis: '45%', minHeight: 96, padding: 12, gap: 8, alignItems: 'center', justifyContent: 'center', borderRadius: R.lg, backgroundColor: pressed ? C.primaryMuted : C.primarySoft })}><Ic n={icon} size={28} color={C.primary} /><T s={14} w={600} lh={1.25} center>{label}</T></Pressable>
    ))}</Row>
  </Dialog>
));
