// Port of ui_kit/lib/src/agreement.dart (ADR-044): the person form, uploads and read-only parts of the rent agreement, for all apps.
// Field names match the server; `l` turns a field, option or status into the app's language.
import React from 'react';
import { fmtDate, indianMobile, inr, toDate, today, addDays } from '../core/format';
import type { Rec } from '../core/money';
import { Rules } from '../core/rules';
import { Btn, Card, Detail, H2, Row, T, Tile } from './base';
import { Bind, DateField, Field, type FormState } from './form';
import { Ic } from './icons';
import { C, type Tone } from './theme';

export type AgrText = (key: string) => string;
export type Uploaded = { key: string; name: string };
export type AgrUpload = (imagesOnly: boolean) => Promise<Uploaded | null>;
export const agreementTone = (s?: string | null): Tone => (({ REGISTERED: 'success', REJECTED: 'danger', IN_PROCESS: 'primary', CANCELLED: 'neutral' }) as Record<string, Tone>)[s ?? ''] ?? 'warning';

const WITNESS = ['name', 'mobile', 'address', 'aadhaarLast4'], PERSON = ['name', 'mobile', 'email', 'occupation', 'address', 'aadhaarLast4', 'panLast4'];
/** Form values of a person from what was saved or is known. */
export function personForm(m?: Rec | null, witness = false): Rec {
  const a = m ?? {}, v: Rec = {};
  for (const k of witness ? WITNESS : PERSON) v[k] = a[k] ?? '';
  v.mobile = v.mobile.replace('+91', '');
  if (!witness) v.dateOfBirth = a.dateOfBirth ?? null;
  for (const k in a) if (k.endsWith('Key') && typeof a[k] === 'string') v[k] = a[k];
  return v;
}
/** What is sent for a person. */
export function personJson(v: Rec, witness = false): Rec {
  const out: Rec = {};
  for (const k of witness ? WITNESS : PERSON) out[k] = v[k].trim() || null;
  out.mobile = indianMobile(v.mobile);
  if (!witness) { out.panLast4 = v.panLast4.trim().toUpperCase(); out.dateOfBirth = v.dateOfBirth; }
  for (const k in v) if (k.endsWith('Key') && v[k]) out[k] = v[k];
  return out;
}

const MAX: Record<string, number> = { address: 300, name: 120, email: 120, occupation: 60, aadhaarLast4: 4, panLast4: 4 };
export function PersonFields({ f, l, witness, emailRequired }: { f: FormState<any>; l: AgrText; witness?: boolean; emailRequired?: boolean }) {
  const optional = (k: string) => k === 'occupation' || (k === 'email' && !emailRequired);
  const check = (k: string) => (x: string) => {
    const v = (x ?? '').trim();
    if (!v) return !optional(k) && l('required');
    if (k === 'mobile') return !indianMobile(v) && l('badMobile');
    if (k === 'email') return !Rules.email(v) && l('badEmail');
    if (k === 'aadhaarLast4') return !/^\d{4}$/.test(v) && l('badLast4');
    return k === 'panLast4' && !/^[0-9A-Za-z]{4}$/.test(v) && l('badLast4');
  };
  return (
    <>
      {(witness ? WITNESS : PERSON).map((k) => (
        <React.Fragment key={k}>
          <Field f={f} k={k} label={l(k) + (optional(k) ? '' : ' *')} maxLength={MAX[k]} lines={k === 'address' ? 2 : 1} prefix={k === 'mobile' ? '+91' : undefined} rule={check(k)}
            inputMode={k === 'mobile' ? 'tel' : k === 'email' ? 'email' : k === 'aadhaarLast4' ? 'numeric' : undefined} autoCapitalize={k === 'email' ? 'none' : k === 'panLast4' ? 'characters' : undefined} />
          {k === 'mobile' && !witness && <DateField f={f} k="dateOfBirth" label={l('dateOfBirth') + ' *'} first="1920-01-01" last={addDays(today(), -1)} rule={(v) => !v && l('required')} />}
        </React.Fragment>
      ))}
      <T s={12} c={C.textMuted}>{l('idHelp')}</T>
    </>
  );
}
/** Upload rows; a missing required one is an error when the form is checked. The file's name is kept in the form as `<key>Name`. */
export function Uploads({ f, keys, l, upload, optional = [] }: { f: FormState<any>; keys: string[]; l: AgrText; upload: AgrUpload; optional?: string[] }) {
  return (
    <>
      {keys.map((k) => {
        const has = !!f.v[k], err = f.err[k];
        return (
          <Bind key={k} f={f} k={k} rule={(v) => !v && !optional.includes(k) && l('needFile')}>
            <Tile lead={<Ic n={has ? 'check_circle' : 'upload_file'} size={22} color={has ? C.success : C.textSecondary} />} title={l(k) + (optional.includes(k) ? '' : ' *')}
              sub={<T s={13} c={err ? C.danger : C.textMuted} max={2}>{err ?? f.v[k + '_name'] ?? (has ? l('uploaded') : l(k === 'photoKey' ? 'imageRule' : 'fileRule'))}</T>}
              trail={<Btn kind="outlined" small testID={'upload-' + k} label={l(has ? 'replace' : 'upload')} onPress={async () => { const r = await upload(k === 'photoKey'); if (r) f.set({ [k]: r.key, [k + '_name']: r.name }); }} />} />
          </Bind>
        );
      })}
    </>
  );
}

const ORDER = ['startDate', 'endDate', 'months', 'rent', 'deposit', 'purpose', 'lockInMonths', 'noticeMonths', 'maintenance', 'maintenanceAmount', 'name', 'mobile', 'email', 'dateOfBirth', 'occupation', 'address', 'aadhaarLast4', 'panLast4', 'proofType'];
const FILES = ['aadhaarKey', 'panKey', 'photoKey', 'addressProofKey', 'ownershipKey', 'electricityKey'];
/** One part, read-only. Documents get an open button only with `onOpen` and when the part holds their keys. */
export function PartCard({ title, part, l, onOpen, extra = [] }: { title: string; part?: Rec | null; l: AgrText; onOpen?: (key: string) => unknown; extra?: [string, string][] }) {
  const p = part ?? {};
  const value = (k: string) => (['startDate', 'endDate', 'dateOfBirth'].includes(k) ? fmtDate(p[k]) : ['rent', 'deposit', 'maintenanceAmount'].includes(k) ? inr(p[k]) : ['purpose', 'maintenance', 'proofType'].includes(k) ? l(p[k]) : String(p[k]));
  const rows = [...extra, ...ORDER.filter((k) => p[k] != null && p[k] !== '').map((k) => [l(k), value(k)] as [string, string])], files = onOpen ? FILES.filter((k) => p[k]) : [];
  return (
    <Card pad={16}>
      <H2>{title}</H2>
      {rows.map(([k, v]) => <Detail key={k} k={k} v={v} kw={170} gap={3} />)}
      {files.length > 0 && <Row wrap gap={8} style={{ marginTop: 8 }}>{files.map((k) => <Btn key={k} kind="outlined" small icon="open_in_new" label={l(k)} onPress={() => onOpen!(p[k])} />)}</Row>}
    </Card>
  );
}
/** Whole months from start to end, both days included (1 Dec – 31 Oct = 11), at least 1. */
export function agreementMonths(start: string, end: string): number {
  const s = toDate(start), e = toDate(addDays(end, 1));
  return Math.max(1, (e.getFullYear() - s.getFullYear()) * 12 + e.getMonth() - s.getMonth() - (e.getDate() < s.getDate() ? 1 : 0));
}
