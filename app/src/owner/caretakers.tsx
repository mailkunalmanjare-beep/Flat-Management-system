// P1-CTK-01, the owner's side: who the caretakers are, their login, and how much cash each one took.
import * as Clipboard from 'expo-clipboard';
import React from 'react';
import { View } from 'react-native';
import { config } from '../core/config';
import { fmtDate, inr } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { use } from '../core/store';
import { openUrl } from '../device';
import { Btn, Card, Col, EmptyState, IconTile, Initials, Line, Row, T } from '../ui/base';
import { Art } from '../ui/art';
import { Bind, Check, Field, FormDialog, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { confirm, Dialog, openDialog, toast } from '../ui/overlay';
import { C, isWeb, usePhone } from '../ui/theme';
import { ask, counts, Frame, Load, Page, required, t, write } from './ui';

const local = (phone: string) => phone.replace('+91', '');
const site = () => (isWeb && typeof window !== 'undefined' && window.location?.origin) || config.adminSiteUrl;

export function CaretakersScreen() {
  const q = useLoad(() => api.get('/caretakers') as Promise<Rec[]>, 'caretakers', { keep: true }), phone = usePhone();
  const add = async () => { const made = await openDialog<Rec>((close) => <CaretakerDialog close={close} />); if (made) { await q.reload(); await showLogin(made); } };
  const button = <Btn testID="addCaretaker" icon="person_add_alt" label={t.addCaretaker} onPress={add} />;
  const can = (icon: string, c: string, text: string) => <Row key={text} gap={10}><Ic n={icon} size={20} color={c} /><T style={{ flex: 1 }}>{text}</T></Row>;
  return (
    <Frame title={t.navCaretakers} actions={phone ? undefined : button}>
      <Page>
        <Card gap={14}>
          <Row gap={14}><Art pic="caretaker" size={104} /><T c={C.textSecondary} style={{ flex: 1 }}>{t.ckIntro}</T></Row>
          <Row wrap top style={{ columnGap: 32, rowGap: 14 }}>
            <View style={{ flexGrow: 1, flexBasis: 240, gap: 8 }}>{[t.ckCanCash, t.ckCanMeters, t.ckCanComplaints].map((x) => can('check_circle', C.success, x))}</View>
            <View style={{ flexGrow: 1, flexBasis: 240, gap: 8 }}>{[t.ckCantProfit, t.ckCantDelete].map((x) => can('block', C.danger, x))}</View>
          </Row>
          {phone && button}
        </Card>
        <Load of={q}>{(list, reload) => (list.length ? <Col gap={12}>{list.map((k) => <Person key={k.id} k={k} reload={reload} />)}</Col> : <EmptyState icon="people_outline" art={null} message={t.ckNobody} />)}</Load>
      </Page>
    </Frame>
  );
}
function Person({ k, reload }: { k: Rec; reload: () => Promise<void> }) {
  const all = use(counts).properties, where = k.propertyIds ? all.filter((p) => k.propertyIds.includes(p.id)).map((p) => p.name).join(', ') : t.allProperties;
  const edit = async () => { if (await openDialog((close) => <CaretakerDialog k={k} close={close} />)) await reload(); };
  const password = async () => { if (await confirm({ title: t.makePassword, body: t.newPasswordHelp(k.name), ok: t.makePassword, cancel: t.cancel })) await showLogin({ ...k, ...(await api.post(`/caretakers/${k.id}/password`, {})) }); };
  const remove = async () => { if ((await ask(t.ckRemoveBody(k.name), t.remove)) && (await write(() => api.delete('/caretakers/' + k.id)))) await reload(); };
  return (
    <Card testID={'caretaker-' + k.id} gap={14}>
      <Row gap={12}><Initials name={k.name} size={46} /><Col flex><T s={16} w={600}>{k.name}</T><T s={13} c={C.textMuted}>{[k.phone, where].filter(Boolean).join(' · ')}</T><T s={13} c={k.lastLoginAt ? C.textMuted : C.warning}>{k.lastLoginAt ? t.ckLastLogin(fmtDate(k.lastLoginAt)) : t.ckNoLogin}</T></Col></Row>
      <Row gap={12}><IconTile n="payments_outlined" t="success" /><View style={{ flex: 1 }}><T s={13} c={C.textMuted}>{t.ckCollected}</T><T s={20} w={600}>{inr(k.collected)}</T></View></Row>
      <Line />
      <Row wrap gap={8}><Btn small kind="outlined" icon="lock_outline" label={t.makePassword} onPress={password} /><Btn small kind="outlined" icon="edit_outlined" label={t.edit} onPress={edit} /><Btn small kind="text" danger label={t.remove} onPress={remove} /></Row>
    </Card>
  );
}
function CaretakerDialog({ k, close }: { k?: Rec; close: (v?: any) => void }) {
  const list = use(counts).properties, f = useForm({ name: k?.name ?? '', phone: '', all: !k?.propertyIds, ids: (k?.propertyIds ?? []) as string[] }), v = f.v;
  const save = async () => {
    const body = { name: v.name.trim(), propertyIds: v.all ? null : v.ids };
    if (k) { await api.put('/caretakers/' + k.id, body); return true; }
    const phone = '+91' + v.phone.replace(/\s/g, '');
    return { ...body, phone, ...(await api.post('/caretakers', { ...body, phone })) };
  };
  return (
    <FormDialog title={k ? t.editCaretaker : t.addCaretaker} close={close} f={f} save={save}>
      <Field f={f} k="name" label={t.fullName} placeholder="Raju Pawar" autoCapitalize="words" rule={required} />
      {!k && <Field f={f} k="phone" label={t.mobile} prefix="+91" inputMode="tel" rule={(x) => !/^[6-9]\d{9}$/.test(x.replace(/\s/g, '')) && t.tenDigitMobile} />}
      {(list.length > 1 || !v.all) && (
        <Bind f={f} k="ids" rule={(x) => !v.all && !x.length && t.chooseProperty}>
          <T s={13} w={500} c={C.textLabel}>{t.ckWhere}</T>
          <Check testID="allPlaces" on={v.all} label={t.allProperties} onChange={(all) => f.set({ all })} />
          {!v.all && list.map((p) => <Check key={p.id} testID={'place' + p.id} on={v.ids.includes(p.id)} label={p.name} onChange={(on) => f.set({ ids: on ? [...v.ids, p.id] : v.ids.filter((x) => x !== p.id) })} />)}
          {f.err.ids && <T s={12} c={C.danger}>{f.err.ids}</T>}
        </Bind>
      )}
    </FormDialog>
  );
}
/** The password is shown once: the owner sends it to the caretaker now. */
function showLogin(k: Rec) {
  const id = local(k.phone), message = t.ckMessage(k.name, site(), id, k.password), line = (a: string, b: string) => <Row gap={8} style={{ paddingVertical: 4 }}><View style={{ width: 130 }}><T c={C.textMuted}>{a}</T></View><View style={{ flex: 1 }}><T w={600} sel>{b}</T></View></Row>;
  return openDialog((close) => (
    <Dialog title={t.ckReady} icon={<Art pic="caretaker" size={130} />} close={() => close()} actions={[
      { label: t.close, kind: 'text', onPress: () => close() }, { label: t.copyDetails, icon: 'copy', kind: 'text', onPress: async () => { await Clipboard.setStringAsync(message); toast(t.detailsCopied); } },
      { label: t.shareWhatsapp, testID: 'shareCaretaker', icon: 'chat_outlined', onPress: () => openUrl(`https://wa.me/${k.phone.replace('+', '')}?text=${encodeURIComponent(message)}`) },
    ]}>{line(t.website, site())}{line(t.loginId, id)}{line(t.password, k.password)}<T s={13} c={C.textMuted} style={{ marginTop: 8 }}>{t.ckPasswordOnce}</T></Dialog>
  ));
}
