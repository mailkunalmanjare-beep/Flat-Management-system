// P1-OCC-10: who moves in. A family (one tenant, a family photo) or bachelors (each person with their papers; one of them pays).
import React, { useState } from 'react';
import { Image, Pressable, View } from 'react-native';
import { today } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { pickPhoto, type Picked } from '../device';
import { Btn, Card, Chip, Col, IconTile, Initials, Row, T, Tile } from '../ui/base';
import { Art, type ArtName } from '../ui/art';
import { Bind, Check, DateField, Field, SelectField, useForm, type FormState } from '../ui/form';
import { confirm, Dialog, openDialog } from '../ui/overlay';
import { C, R } from '../ui/theme';
import { remember } from './property_photo';
import { required, t, upload } from './ui';

type Form = FormState<any>;
export type House = 'FAMILY' | 'BACHELORS';
/** `send` gives the key once the photo is stored: sending starts at once, Save waits for it (and tries again after a failure). */
type Paper = { docType: string; fileName: string; uri?: string; send: () => Promise<string> };
export type Papers = Record<string, Paper | undefined>;
export type Mate = { id: number; name: string; phone: string; /** Family members only. */ relation: string | null; papers: Papers; occupation: string; address: string; born: string | null; emergencyName: string; emergencyPhone: string };
export const PAPERS = ['AADHAAR', 'PAN', 'PHOTO'];
const RELATIONS = ['WIFE', 'HUSBAND', 'SON', 'DAUGHTER', 'FATHER', 'MOTHER', 'BROTHER', 'SISTER', 'GRANDFATHER', 'GRANDMOTHER', 'FATHER_IN_LAW', 'MOTHER_IN_LAW', 'SON_IN_LAW', 'DAUGHTER_IN_LAW', 'OTHER'];
const ICONS: Record<string, string> = { OTHER: 'description_outlined', AADHAAR: 'badge_outlined', PAN: 'credit_card', PHOTO: 'account_circle', FAMILY_PHOTO: 'family_restroom' };
const digits = (v: string) => v.replace(/\s/g, ''), mobile = (v: string) => (digits(v) ? '+91' + digits(v) : null), mobileRule = (v: string) => !!digits(v) && !/^[6-9]\d{9}$/.test(digits(v)) && t.tenDigitMobile;

function sending(photo: Picked) {
  let key: Promise<string> | undefined;
  const send = () => (key ??= upload('documents', photo).then((k) => { if (photo.uri) remember(k, photo.uri); return k; }, (e) => { key = undefined; throw e; }));
  void send().catch(() => {});
  return send;
}
/** The papers of one person as the server wants them, once all are stored. */
export const documents = (p: Papers) => Promise.all(Object.values(p).filter((x) => !!x).map(async ({ docType, fileName, send }) => ({ docType, fileKey: await send(), fileName })));
const details = async (m: Mate): Promise<Rec> => ({
  ...(m.occupation.trim() ? { occupation: m.occupation.trim() } : {}), ...(m.address.trim() ? { permanentAddress: m.address.trim() } : {}), ...(m.born ? { dateOfBirth: m.born } : {}),
  ...(m.emergencyName.trim() ? { emergencyName: m.emergencyName.trim(), emergencyPhone: mobile(m.emergencyPhone) ?? '' } : {}), documents: await documents(m.papers),
});
const person = async (m: Mate): Promise<Rec> => ({ name: m.name, phone: mobile(m.phone) ?? '', ...(m.relation ? { relation: m.relation } : {}), ...(await details(m)) });
export const persons = (l: Mate[]) => Promise.all(l.map(person));
/** The one who pays; a single person needs no choice. */
export const payerOf = (people: Mate[], payer: number | null) => (people.length === 1 ? people[0] : people.find((p) => p.id === payer));
/** Goes with the lease: the payer's own details and everybody else. */
export const bachelorsBody = async (people: Mate[], payer: Mate) => ({ household: 'BACHELORS', ...(await details(payer)), people: await persons(people.filter((p) => p !== payer)) });

/** Two large buttons: Family or Bachelors. */
export function HouseChoice({ value, onPick }: { value: House | null; onPick: (h: House) => void }) {
  const one = (h: House, art: ArtName, title: string, sub: string) => (
    <Pressable testID={'house-' + h} role="radio" aria-checked={value === h} aria-label={title} onPress={() => onPick(h)} style={({ pressed }) => ({ flexGrow: 1, flexBasis: 220, flexDirection: 'row', alignItems: 'center', gap: 14, padding: 16, minHeight: 84, borderRadius: R.md, borderWidth: 1.5, borderColor: value === h ? C.primary : C.inputBorder, backgroundColor: value === h || pressed ? C.primarySoft : C.surface })}>
      <Art pic={art} size={92} /><View style={{ flex: 1 }}><T s={17} w={600}>{title}</T><T s={13} c={C.textMuted}>{sub}</T></View>
    </Pressable>
  );
  return <Row wrap gap={12}>{one('FAMILY', 'family', t.family, t.familyHelp)}{one('BACHELORS', 'bachelors', t.bachelors, t.bachelorsHelp)}</Row>;
}
/** One paper or photo: choose or take a picture. It shows at once and is sent while the owner goes on. */
export function PaperRow({ type, f }: { type: string; f: Form }) {
  const have = (f.v.papers as Papers)[type];
  const pick = async () => {
    const p = await pickPhoto(false);
    if (!p) return;
    f.set({ papers: { ...f.v.papers, [type]: { docType: type, fileName: p.name, uri: p.uri, send: sending(p) } } });
  };
  return (
    <Tile lead={have?.uri ? <Image source={{ uri: have.uri }} accessibilityLabel={t.enumLabel(type)} style={{ width: 44, height: 44, borderRadius: R.sm }} /> : <IconTile n={ICONS[type]} size={44} t={have ? 'success' : undefined} />}
      title={type === 'OTHER' ? t.otherPaper : t.enumLabel(type)} sub={have ? t.photoAdded : t.optionalWord} trail={<Btn small kind="outlined" testID={'file-' + type} label={have ? t.changePhoto : t.addPhoto} onPress={pick} />} />
  );
}

/** Add or correct one person. Gives the person, 'removed', or nothing. `family`: asks the relation. `taken`: mobile numbers of the others. `onSave`/`onRemove`: for someone already saved. */
type PersonProps = { m?: Mate; others?: Mate[]; taken: string[]; family?: boolean; onSave?: (m: Mate) => Promise<unknown>; onRemove?: () => Promise<boolean>; close: (v?: Mate | 'removed') => void };
function PersonDialog({ m, others = [], taken, family, onSave, onRemove, close }: PersonProps) {
  const f = useForm({ relation: m?.relation ?? null, personName: m?.name ?? '', personPhone: m?.phone ?? '', papers: (m?.papers ?? {}) as Papers, occupation: m?.occupation ?? '', address: m?.address ?? '', born: m?.born ?? null, emergencyName: m?.emergencyName ?? '', emergencyPhone: m?.emergencyPhone ?? '' });
  const v = f.v, [more, setMore] = useState(!!(m && (m.occupation || m.address || m.born || m.emergencyName)));
  const save = async () => {
    if (!f.ok()) return;
    const r: Mate = { id: m?.id ?? Math.max(0, ...others.map((o) => o.id)) + 1, name: v.personName.trim().replace(/\s+/g, ' '), relation: family ? v.relation : null, phone: digits(v.personPhone), papers: v.papers, occupation: v.occupation, address: v.address, born: v.born, emergencyName: v.emergencyName, emergencyPhone: digits(v.emergencyPhone) };
    await onSave?.(r);
    close(r);
  };
  return (
    <Dialog title={m ? m.name : family ? t.addMember : t.addPerson} width={520} close={() => close()} actions={[m ? { label: t.remove, testID: 'removePerson', kind: 'text', danger: true, onPress: async () => { if (!onRemove || (await onRemove())) close('removed'); } } : { label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.save, testID: 'savePerson', onPress: save }]}>
      <Col gap={16}>
        <Field f={f} k="personName" label={t.fullName} placeholder="Rahul Sharma" autoCapitalize="words" rule={required} />
        {family && <SelectField f={f} k="relation" label={t.relationLabel} options={RELATIONS.map((value) => ({ value, label: t.relation(value) }))} rule={(x) => !x && t.chooseRelation} />}
        <Field f={f} k="personPhone" label={t.mobileOptional} prefix="+91" inputMode="tel" rule={(x) => mobileRule(x) || (!!digits(x) && taken.includes(digits(x)) && t.sameMobile)} />
        <Col gap={4}>{[...PAPERS, 'OTHER'].map((type) => <PaperRow key={type} type={type} f={f} />)}</Col>
        {!more ? <Btn kind="text" icon="add" label={t.moreDetails} style={{ alignSelf: 'flex-start' }} onPress={() => setMore(true)} /> : (
          <>
            <Field f={f} k="occupation" label={t.workOrCollege} maxLength={100} /><Field f={f} k="address" label={t.permanentAddress} lines={2} maxLength={500} /><DateField f={f} k="born" label={t.dateOfBirth} first="1930-01-01" last={today()} clear />
            <Field f={f} k="emergencyName" label={t.parentName} autoCapitalize="words" rule={(x) => !x.trim() && !!digits(v.emergencyPhone) && t.required} /><Field f={f} k="emergencyPhone" label={t.parentMobile} prefix="+91" inputMode="tel" rule={mobileRule} />
          </>
        )}
      </Col>
    </Dialog>
  );
}
/** The people added so far, and a button for one more: bachelors (form value `people`) or, after the main person, the family (`relatives`; may stay empty). */
export function PeopleList({ f, family }: { f: Form; family?: boolean }) {
  const k = family ? 'relatives' : 'people', people = f.v[k] as Mate[], main = f.v.name.trim();
  const edit = async (m?: Mate) => {
    const others = people.filter((p) => p !== m), taken = [...others.map((o) => o.phone), ...(family ? [digits(f.v.phone)] : [])].filter(Boolean), r = await openDialog<Mate | 'removed'>((close) => <PersonDialog m={m} others={others} taken={taken} family={family} close={close} />);
    if (r) f.set({ [k]: r === 'removed' ? others : m ? people.map((p) => (p === m ? r : p)) : [...people, r], ...(r === 'removed' && f.v.payer === m!.id ? { payer: null } : {}) });
  };
  return (
    <Bind f={f} k={k} rule={(x: Mate[]) => !family && (!x.length ? t.addPeopleFirst : x.length === 1 && !x[0].phone && t.payerNeedsMobile)}>
      <Col gap={10}>
        {family && !!main && <Card pad={0}><Tile pad={14} lead={<Initials name={main} size={42} />} title={main} sub={digits(f.v.phone)} trail={<Chip label={t.mainPerson} t="primary" />} /></Card>}
        {people.map((p, i) => {
          const n = PAPERS.filter((x) => p.papers[x]).length;
          return <Card key={p.id} pad={0}><Tile pad={14} testID={'person-' + i} lead={<Initials name={p.name} size={42} />} title={p.name} sub={family ? [t.relation(p.relation!), p.phone].filter(Boolean).join(' · ') : p.phone || t.noMobile} trail={<Chip label={t.papersAdded(n, PAPERS.length)} t={n === PAPERS.length ? 'success' : 'neutral'} />} onPress={() => edit(p)} /></Card>;
        })}
        <Btn kind="outlined" icon="person_add_alt" testID="addPerson" label={family ? t.addMember : t.addPerson} onPress={() => edit()} />
        {f.err[k] && <T s={13} c={C.danger}>{f.err[k]}</T>}
      </Col>
    </Bind>
  );
}
/** P1-OCC-11: a family member of a flat that already has its tenant: add, correct or remove. True when something was saved. */
export async function familyMemberDialog({ flatId, o, taken = [] }: { flatId: string; o?: Rec; taken?: (string | null)[] }): Promise<boolean> {
  const ten = (x?: string | null) => (x ?? '').replace('+91', ''), e = o?.emergency_contact ?? {};
  const m: Mate | undefined = o && { id: 1, name: o.name, phone: ten(o.phone), relation: o.relation ?? null, papers: {}, occupation: o.occupation ?? '', address: o.permanent_address ?? '', born: o.date_of_birth ?? null, emergencyName: e.name ?? '', emergencyPhone: ten(e.phone) };
  let id = o?.id as string | undefined; // kept when a paper fails after the person was saved: Save again does not add them twice
  const onSave = async (p: Mate) => {
    const { documents: papers, ...rest } = await person(p), body = { ...rest, flatId, kind: 'FAMILY', email: o?.email ?? null, occupation: p.occupation, permanentAddress: p.address, emergencyName: p.emergencyName, emergencyPhone: mobile(p.emergencyPhone) ?? '' };
    if (id) await api.put('/occupants/' + id, body); else id = (await api.post('/occupants', body)).id;
    for (const d of papers) await api.post(`/occupants/${id}/documents`, d);
  };
  const onRemove = async () => (await confirm({ title: `${t.remove}: ${o!.name}`, body: t.removeMemberBody, ok: t.remove, cancel: t.cancel, danger: true })) && (await api.delete('/occupants/' + id), true);
  return !!(await openDialog<Mate | 'removed'>((close) => <PersonDialog family m={m} taken={taken.map(ten).filter(Boolean)} onSave={onSave} onRemove={onRemove} close={close} />));
}
/** One of the people is the main person: the bill, reminders and login go to them. */
export function PayerChoice({ f }: { f: Form }) {
  const people = f.v.people as Mate[];
  return (
    <Bind f={f} k="payer" rule={() => { const p = payerOf(people, f.v.payer); return !p ? t.choosePayer : !p.phone && t.payerNeedsMobile; }}>
      <Col gap={4}>
        {people.map((p, i) => <Check key={p.id} radio testID={'payer-' + i} on={f.v.payer === p.id} label={p.name} sub={p.phone || t.noMobile} onChange={() => f.set({ payer: p.id })} />)}
        {f.err.payer && <T s={13} c={C.danger}>{f.err.payer}</T>}
      </Col>
    </Bind>
  );
}
/** "Bachelors · 4" on the flat's page. */
export const houseLabel = (lease: Rec | null, tenants: number) => (lease?.household === 'BACHELORS' ? `${t.bachelors} · ${tenants}` : lease?.household === 'FAMILY' ? t.family : null);
