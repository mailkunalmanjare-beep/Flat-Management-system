// P1-OCC-09: bring an old register in. A photo of each page (or an Excel file) is read by the AI into rows;
// the owner checks and corrects every row here, then "Add all" saves the tenants, their family and rent.
import React, { useState } from 'react';
import { View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { pickFile, pickPhoto, type Picked } from '../device';
import { Btn, Card, Col, H2, IconBtn, Note, Row, T } from '../ui/base';
import { DateInput, Input, Select } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { act, toast } from '../ui/overlay';
import { C } from '../ui/theme';
import { allFlats, amountOf, FieldRow, flatWhere, Load, refreshCounts, t } from './ui';

type Line = { key: number; flatId: string | null; flat: string | null; name: string; phone: string; rent: string; deposit: string; start: string | null; family: string; notes: string | null; error?: string };
let made = 0;
const local = (p?: string | null) => (p ?? '').replace(/^\+91/, '');
const money = (n?: number | null) => (n == null ? '' : String(n));
const blank = (): Line => ({ key: ++made, flatId: null, flat: null, name: '', phone: '', rent: '', deposit: '', start: null, family: '', notes: null });
/** "Sita 9812300009 (Wife), Baby" → people. */
export const people = (s: string) => s.split(/[,;\n]/).map((x) => x.trim()).filter(Boolean).map((x) => {
  const m = x.match(/(?:\+?91[\s-]?)?([6-9](?:[\s-]?\d){9})(?!\d)/), d = m ? m[1].replace(/\D/g, '') : '';
  return { name: (m ? x.replace(m[0], '') : x).replace(/\(.*?\)/g, '').replace(/\s+/g, ' ').trim(), phone: d ? '+91' + d : null };
}).filter((m) => m.name);
const isMobile = (s: string) => s.trim() === '' || /^[6-9]\d{9}$/.test(s.replace(/\s/g, ''));
const isMoney = (s: string) => s.trim() === '' || Number(amountOf(s)) >= 0;
/** What is wrong with a row, or null. */
const problem = (l: Line) => !l.flatId ? t.regPickFlat : !l.name.trim() ? t.regNeedName : !isMobile(l.phone) ? t.regBadMobile
  : people(l.family).some((m) => /\d/.test(m.name)) ? t.regBadFamily : !isMoney(l.rent) || !isMoney(l.deposit) ? t.invalidNumber : null;

export function RegisterTab() {
  const q = useLoad(allFlats, 'register-flats');
  return <Load of={q}>{(flats) => <Register flats={flats} />}</Load>;
}
function Register({ flats }: { flats: Rec[] }) {
  const [lines, setLines] = useState<Line[]>([]), [busy, setBusy] = useState<string | null>(null), [tried, setTried] = useState(false);
  const flatOptions = [{ value: null as string | null, label: t.regChooseFlat }, ...flats.map((f) => ({ value: f.id as string | null, label: flatWhere(f) }))];
  const change = (key: number, v: Partial<Line>) => setLines((x) => x.map((l) => (l.key === key ? { ...l, ...v, error: undefined } : l)));

  const read = async (file: Picked | null) => {
    if (!file) return;
    setBusy(t.regReading);
    try {
      const r = await api.postFile('/register/read', file.name, file.bytes);
      const got: Line[] = (r.rows as Rec[]).map((x) => ({
        ...blank(), flatId: x.flatId, flat: x.flat, name: x.name ?? '', phone: local(x.phone), rent: money(x.rent), deposit: money(x.deposit), start: x.startDate, notes: x.notes,
        family: (x.family as Rec[]).map((m) => [m.name, local(m.phone), m.relation && `(${m.relation})`].filter(Boolean).join(' ')).join(', '),
      }));
      setLines((x) => [...x, ...got]);
      toast(got.length ? t.regFound(got.length) : t.regNoneFound);
    } finally { setBusy(null); }
  };
  const photo = (camera: boolean) => act(async () => read(await pickPhoto(camera)));
  const excel = () => act(async () => read(await pickFile('.xlsx')));

  const addAll = async () => {
    setTried(true);
    if (lines.some(problem)) return toast(t.regFixFirst);
    setBusy(t.regAdding);
    try {
      const r = await api.post('/register/import', { rows: lines.map((l) => ({
        flatId: l.flatId, name: l.name.trim().replace(/\s+/g, ' '), phone: l.phone.trim() ? '+91' + l.phone.replace(/\s/g, '') : null,
        rent: amountOf(l.rent) || null, deposit: amountOf(l.deposit) || null, startDate: l.start, family: people(l.family),
      })) });
      const res = r.results as Rec[], added = res.filter((x) => x.ok).length;
      setLines((x) => x.flatMap((l, i) => (res[i]?.ok ? [] : [{ ...l, error: res[i]?.message }])));
      setTried(false); refreshCounts();
      toast(t.regAdded(added));
    } finally { setBusy(null); }
  };

  return (
    <>
      <Card gap={12}>
        <H2>{t.regTitle}</H2>
        <T c={C.textSecondary}>{t.regHelp}</T>
        <Row wrap gap={8}>
          <Btn testID="regCamera" icon="photo_camera" label={t.regCamera} onPress={() => photo(true)} disabled={!!busy} />
          <Btn testID="regGallery" kind="outlined" icon="photo_library" label={t.regGallery} onPress={() => photo(false)} disabled={!!busy} />
          <Btn testID="regExcel" kind="outlined" icon="table_chart" label={t.regExcel} onPress={excel} disabled={!!busy} />
        </Row>
        <T s={13} c={C.textMuted}>{t.regTips}</T>
        {busy && <Note icon="hourglass_empty" t="primary">{busy}</Note>}
      </Card>
      {lines.length > 0 && <T w={600}>{t.regCheck(lines.length)}</T>}
      {lines.map((l, i) => {
        const wrong = l.error ?? (tried ? problem(l) : null);
        return (
          <Card key={l.key} testID={'regRow' + i} gap={10} style={wrong ? { borderWidth: 1, borderColor: C.danger } : undefined}>
            <Row gap={8}>
              <T w={600} style={{ flex: 1 }}>{`${i + 1}. ${l.name || t.regNewRow}`}</T>
              <IconBtn testID={'regRemove' + i} n="delete_outline" label={t.delete} onPress={() => setLines((x) => x.filter((y) => y.key !== l.key))} />
            </Row>
            {(l.flat || l.notes) && <T s={12} c={C.textMuted}>{[l.flat && t.regWritten(l.flat), l.notes].filter(Boolean).join(' · ')}</T>}
            <FieldRow>
              <Select testID={'regFlat' + i} label={t.flat} value={l.flatId} options={flatOptions} onChange={(flatId) => change(l.key, { flatId })} />
              <Input testID={'regName' + i} label={t.fullName} value={l.name} onChange={(name) => change(l.key, { name })} />
              <Input testID={'regPhone' + i} label={t.mobile} prefix="+91" inputMode="tel" value={l.phone} onChange={(phone) => change(l.key, { phone })} />
            </FieldRow>
            <FieldRow>
              <Input testID={'regRent' + i} label={t.monthlyRent} prefix="₹" inputMode="decimal" value={l.rent} onChange={(rent) => change(l.key, { rent })} />
              <Input testID={'regDeposit' + i} label={t.depositAmount} prefix="₹" inputMode="decimal" value={l.deposit} onChange={(deposit) => change(l.key, { deposit })} />
              <DateInput testID={'regStart' + i} label={t.leaseStartDate} value={l.start} clear onChange={(start) => change(l.key, { start })} />
            </FieldRow>
            <Input testID={'regFamily' + i} label={t.regFamily} help={t.regFamilyHelp} value={l.family} onChange={(family) => change(l.key, { family })} />
            {!l.rent.trim() && <T s={12} c={C.textMuted}>{t.regNoRent}</T>}
            {wrong && <T s={13} c={C.danger}>{wrong}</T>}
          </Card>
        );
      })}
      {lines.length > 0 && (
        <View style={{ gap: 8 }}>
          <Row wrap gap={8}>
            <Btn testID="regAddAll" icon="group_add" label={t.regAddAll(lines.length)} onPress={addAll} disabled={!!busy} />
            <Btn testID="regAddRow" kind="text" icon="add" label={t.regAddRow} onPress={() => setLines((x) => [...x, blank()])} />
          </Row>
          <T s={12} c={C.textMuted}>{t.regBills(fmtDate(new Date().toISOString().slice(0, 10)))}</T>
        </View>
      )}
      {!lines.length && !busy && <Col><Btn testID="regAddRow" kind="text" icon="add" label={t.regTypeInstead} onPress={() => setLines([blank()])} style={{ alignSelf: 'flex-start' }} /></Col>}
    </>
  );
}
