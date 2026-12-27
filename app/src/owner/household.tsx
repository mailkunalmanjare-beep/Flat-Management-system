// P1-OCC-10: who moves in. A family (one tenant, a family photo) or bachelors (each person with their papers; one of them pays).
import React, { useState } from 'react';
import { Image, Pressable, View } from 'react-native';
import { today } from '../core/format';
import type { Rec } from '../core/money';
import { pickPhoto } from '../device';
import { Btn, Card, Chip, Col, IconTile, Initials, Row, T, Tile } from '../ui/base';
import { Bind, Check, DateField, Field, useForm, type FormState } from '../ui/form';
import { Dialog, openDialog } from '../ui/overlay';
import { C, R } from '../ui/theme';
import { remember } from './property_photo';
import { required, t, upload } from './ui';

export type House = 'FAMILY' | 'BACHELORS';
type Paper = { docType: string; fileKey: string; fileName: string; uri?: string };
export type Papers = Record<string, Paper | undefined>;
export type Mate = { id: number; name: string; phone: string; papers: Papers; occupation: string; address: string; born: string | null; emergencyName: string; emergencyPhone: string };
const PAPERS = ['AADHAAR', 'PAN', 'PHOTO'], ICONS: Record<string, string> = { AADHAAR: 'badge_outlined', PAN: 'credit_card', PHOTO: 'account_circle', FAMILY_PHOTO: 'family_restroom' };
const digits = (v: string) => v.replace(/\s/g, ''), mobile = (v: string) => (digits(v) ? '+91' + digits(v) : null), mobileRule = (v: string) => !!digits(v) && !/^[6-9]\d{9}$/.test(digits(v)) && t.tenDigitMobile;

/** The papers of one person as the server wants them. */
export const documents = (p: Papers) => Object.values(p).filter((x) => !!x).map(({ docType, fileKey, fileName }) => ({ docType, fileKey, fileName }));
const details = (m: Mate): Rec => ({
  ...(m.occupation.trim() ? { occupation: m.occupation.trim() } : {}), ...(m.address.trim() ? { permanentAddress: m.address.trim() } : {}), ...(m.born ? { dateOfBirth: m.born } : {}),
  ...(m.emergencyName.trim() ? { emergencyName: m.emergencyName.trim(), emergencyPhone: mobile(m.emergencyPhone) ?? '' } : {}), documents: documents(m.papers),
});
/** The one who pays; a single person needs no choice. */
export const payerOf = (people: Mate[], payer: number | null) => (people.length === 1 ? people[0] : people.find((p) => p.id === payer));
/** Goes with the lease: the payer's own details and everybody else. */
export const bachelorsBody = (people: Mate[], payer: Mate) => ({ household: 'BACHELORS', ...details(payer), people: people.filter((p) => p !== payer).map((p) => ({ name: p.name, phone: mobile(p.phone) ?? '', ...details(p) })) });

/** Two large buttons: Family or Bachelors. */
export function HouseChoice({ value, onPick }: { value: House | null; onPick: (h: House) => void }) {
  const one = (h: House, icon: string, title: string, sub: string) => (
    <Pressable testID={'house-' + h} role="radio" aria-checked={value === h} aria-label={title} onPress={() => onPick(h)} style={({ pressed }) => ({ flexGrow: 1, flexBasis: 220, flexDirection: 'row', alignItems: 'center', gap: 14, padding: 16, minHeight: 84, borderRadius: R.md, borderWidth: 1.5, borderColor: value === h ? C.primary : C.inputBorder, backgroundColor: value === h || pressed ? C.primarySoft : C.surface })}>
      <IconTile n={icon} size={48} /><View style={{ flex: 1 }}><T s={17} w={600}>{title}</T><T s={13} c={C.textMuted}>{sub}</T></View>
    </Pressable>
  );
  return <Row wrap gap={12}>{one('FAMILY', 'family_restroom', t.family, t.familyHelp)}{one('BACHELORS', 'groups', t.bachelors, t.bachelorsHelp)}</Row>;
}
/** One paper or photo: choose or take a picture; it is made smaller and stored at once. */
export function PaperRow({ type, papers, onChange }: { type: string; papers: Papers; onChange: (p: Papers) => void }) {
  const have = papers[type];
  const pick = async () => {
    const p = await pickPhoto(false);
    if (!p) return;
    const fileKey = await upload('documents', p);
    if (p.uri) remember(fileKey, p.uri);
    onChange({ ...papers, [type]: { docType: type, fileKey, fileName: p.name, uri: p.uri } });
  };
  return (
    <Tile lead={have?.uri ? <Image source={{ uri: have.uri }} accessibilityLabel={t.enumLabel(type)} style={{ width: 44, height: 44, borderRadius: R.sm }} /> : <IconTile n={ICONS[type]} size={44} t={have ? 'success' : undefined} />}
      title={t.enumLabel(type)} sub={have ? t.photoAdded : t.optionalWord} trail={<Btn small kind="outlined" testID={'file-' + type} label={have ? t.changePhoto : t.addPhoto} onPress={pick} />} />
  );
}

/** Add or correct one person. Gives the person, 'removed', or nothing. */
function PersonDialog({ m, others, close }: { m?: Mate; others: Mate[]; close: (v?: Mate | 'removed') => void }) {
  const f = useForm({ personName: m?.name ?? '', personPhone: m?.phone ?? '', papers: (m?.papers ?? {}) as Papers, occupation: m?.occupation ?? '', address: m?.address ?? '', born: m?.born ?? null, emergencyName: m?.emergencyName ?? '', emergencyPhone: m?.emergencyPhone ?? '' });
  const v = f.v, [more, setMore] = useState(!!(m && (m.occupation || m.address || m.born || m.emergencyName)));
  const save = () => {
    if (f.ok()) close({ id: m?.id ?? Math.max(0, ...others.map((o) => o.id)) + 1, name: v.personName.trim().replace(/\s+/g, ' '), phone: digits(v.personPhone), papers: v.papers, occupation: v.occupation, address: v.address, born: v.born, emergencyName: v.emergencyName, emergencyPhone: digits(v.emergencyPhone) });
  };
  return (
    <Dialog title={m ? m.name : t.addPerson} width={520} close={() => close()} actions={[m ? { label: t.remove, testID: 'removePerson', kind: 'text', danger: true, onPress: () => close('removed') } : { label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.save, testID: 'savePerson', onPress: save }]}>
      <Col gap={16}>
        <Field f={f} k="personName" label={t.fullName} placeholder="Rahul Sharma" autoCapitalize="words" rule={required} />
        <Field f={f} k="personPhone" label={t.mobile} prefix="+91" inputMode="tel" placeholder="9876543210" rule={(x) => mobileRule(x) || (!!digits(x) && others.some((o) => o.phone === digits(x)) && t.sameMobile)} />
        <Col gap={4}>{PAPERS.map((type) => <PaperRow key={type} type={type} papers={v.papers} onChange={(papers) => f.set({ papers })} />)}</Col>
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
type Form = FormState<any>;
/** The people added so far (form value `people`), and Add person. */
export function PeopleList({ f }: { f: Form }) {
  const people = f.v.people as Mate[];
  const edit = async (m?: Mate) => {
    const others = people.filter((p) => p !== m), r = await openDialog<Mate | 'removed'>((close) => <PersonDialog m={m} others={others} close={close} />);
    if (r) f.set({ people: r === 'removed' ? others : m ? people.map((p) => (p === m ? r : p)) : [...people, r], ...(r === 'removed' && f.v.payer === m!.id ? { payer: null } : {}) });
  };
  return (
    <Bind f={f} k="people" rule={(x: Mate[]) => (!x.length ? t.addPeopleFirst : x.length === 1 && !x[0].phone && t.payerNeedsMobile)}>
      <Col gap={10}>
        {people.map((p, i) => {
          const n = documents(p.papers).length;
          return <Card key={p.id} pad={0}><Tile pad={14} testID={'person-' + i} lead={<Initials name={p.name} size={42} />} title={p.name} sub={p.phone || t.noMobile} trail={<Chip label={t.papersAdded(n, PAPERS.length)} t={n === PAPERS.length ? 'success' : 'neutral'} />} onPress={() => edit(p)} /></Card>;
        })}
        <Btn kind="outlined" icon="person_add_alt" testID="addPerson" label={t.addPerson} onPress={() => edit()} />
        {f.err.people && <T s={13} c={C.danger}>{f.err.people}</T>}
      </Col>
    </Bind>
  );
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
