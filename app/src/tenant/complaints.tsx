// Port of resident_app/lib/screens/complaints_screen.dart (P2-RCM-01..03).
import React, { useEffect, useState } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { fmtDate, fmtDateTime } from '../core/format';
import { watch } from '../core/live';
import { Btn, Card, Chip, ChoiceChip, EmptyState, H2, IconBtn, IconTile, Row, T } from '../ui/base';
import { PillTabs } from '../ui/data';
import { Field, FormDialog, Input, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { Loaded, useLoad } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { Page, usePanel } from '../ui/shell';
import { C, R, usePhone } from '../ui/theme';
import { db, row, rows, type Rec } from './session';
import { complaintTone, Frame, LoadedPage, Narrow, openStored, pickAndUpload, speak, store, storedLink, useT, useTenant } from './ui';
import { addText, SpeakButton, StoredVoice, VoiceNote } from '../ui/voice';
import { isVoice, type Picked } from '../device';

export const complaintCategories = ['PLUMBING', 'ELECTRICAL', 'CARPENTRY', 'CLEANING', 'SECURITY', 'LIFT', 'PAINTING', 'APPLIANCE', 'OTHER'];
const ICONS: Record<string, string> = { PLUMBING: 'plumbing', ELECTRICAL: 'bolt', CARPENTRY: 'handyman_outlined', CLEANING: 'cleaning_services_outlined', SECURITY: 'shield_outlined', LIFT: 'elevator_outlined', PAINTING: 'format_paint_outlined', APPLIANCE: 'kitchen_outlined' };
export const complaintIcon = (category: string) => ICONS[category] ?? 'build_outlined';
const isDone = (c: Rec) => c.status === 'RESOLVED' || c.status === 'CLOSED';

/** Open / Resolved tabs, the flat's complaints as cards and, from 1100 px, the chosen one's status and chat beside them. */
export function ComplaintsScreen() {
  const phone = usePhone(), { s, t, nav } = useTenant(), [tab, setTab] = useState(0), [sel, setSel] = useState<string>(), side = usePanel() >= 1100;
  const q = useLoad(() => rows(db.from('complaints').select('id, title, category, status, created_at, rating').eq('flat_id', s.flatId!).order('created_at', { ascending: false })), 'complaints:' + s.flatId, { keep: true });
  return (
    <LoadedPage of={q} title={t.navComplaints}>
      {(all) => {
        const open = all.filter((c) => !isDone(c)), done = all.filter(isDone), list = tab === 0 ? open : done, chosen = list.find((c) => c.id === sel) ?? list[0];
        const cards = !list.length ? <EmptyState icon="build_outlined" message={t.noComplaints} /> : list.map((c) => <ComplaintCard key={c.id} c={c} selected={side && c === chosen} onPress={() => (side ? setSel(c.id) : nav.push('/complaints/' + c.id))} />);
        const add = <Btn icon="add" label={t.raiseComplaint} onPress={() => nav.push('/complaints/new')} />;
        return (
          <Frame title={t.navComplaints} subtitle={t.openResolved(open.length, done.length)} wide
            actions={<><PillTabs labels={[t.tabOpen, t.tabResolved]} selected={tab} onSelect={setTab} />{!phone && add}</>} bottom={phone && add}>
            {side && chosen ? (
              <View style={{ flex: 1, flexDirection: 'row', gap: 20, paddingHorizontal: 28, paddingBottom: 28 }}>
                <ScrollView style={{ flex: 4 }} contentContainerStyle={{ gap: 10 }}>{cards}</ScrollView>
                <View style={{ flex: 5, borderWidth: 1, borderColor: C.border, borderRadius: R.card, overflow: 'hidden' }}><ComplaintView key={chosen.id} id={chosen.id} /></View>
              </View>
            ) : <Page gap={10}>{cards}</Page>}
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
function ComplaintCard({ c, selected, onPress }: { c: Rec; selected: boolean; onPress: () => void }) {
  const t = useT(), phone = usePhone(), chip = <Chip label={t.complaintStatus(c.status)} t={complaintTone(c.status)} />;
  return (
    <Pressable role="button" aria-selected={selected} onPress={onPress} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderRadius: R.lg, borderWidth: 1, borderColor: selected ? C.primary : C.border, backgroundColor: selected || pressed ? C.primarySoft : C.surface })}>
      <IconTile n={complaintIcon(c.category)} t="warning" />
      <View style={{ flex: 1, gap: 2 }}><T s={15} w={500}>{c.title}</T><T s={12} c={C.textMuted}>{`${t.complaintCategory(c.category)} · ${t.raisedOn(fmtDate(c.created_at))}`}</T>{phone && <View style={{ marginTop: 6 }}>{chip}</View>}</View>
      {!phone && chip}
    </Pressable>
  );
}

/** P2-RCM-01: category, description, up to 5 photos, preferred visit time. */
export function NewComplaintScreen() {
  const { s, t, nav } = useTenant(), f = useForm({ category: 'PLUMBING', title: '', description: '', visit: '' }), [photos, setPhotos] = useState<{ key: string; name: string }[]>([]), [voice, setVoice] = useState<Picked | null>(null);
  const submit = async () => {
    if (!f.ok()) return;
    const v = f.v, sound = voice ? [(await store(s.api, 'complaints', voice)).key] : [];
    const r = await s.api.post('/resident/complaints', { flatId: s.flatId, category: v.category, title: v.title.trim(), description: v.description.trim(), preferredVisit: v.visit.trim() || null, photoKeys: [...photos.map((p) => p.key), ...sound] });
    void s.refreshCounts();
    nav.replace('/complaints/' + r.id);
  };
  return (
    <Frame title={t.newComplaint}>
      <Narrow gap={16}>
        <SelectField f={f} k="category" label={t.category} options={complaintCategories.map((c) => ({ value: c, label: t.complaintCategory(c) }))} />
        <Field f={f} k="title" label={t.title} rule={(v) => !v.trim() && t.required} />
        <Field f={f} k="description" label={t.describeProblem} lines={4} />
        <Row wrap gap={8}><SpeakButton words={t.voice} toText={(p) => speak(s, p)} onText={(x) => f.set({ description: addText(f.v.description, x) })} /><VoiceNote words={t.voice} value={voice} onChange={setVoice} /></Row>
        <Field f={f} k="visit" label={t.preferredVisit} />
        <Row wrap gap={8}>
          {photos.map((p) => <ChoiceChip key={p.key} icon="close" label={p.name} onPress={() => setPhotos((l) => l.filter((x) => x !== p))} />)}
          {photos.length < 5 && <Btn kind="outlined" small testID="addPhoto" icon="add_a_photo_outlined" label={t.addPhotos(photos.length)} onPress={async () => { const r = await pickAndUpload(s.api, 'complaints', true); if (r) setPhotos((l) => [...l, r]); }} />}
        </Row>
        <Btn testID="submitComplaint" label={t.submit} onPress={submit} />
      </Narrow>
    </Frame>
  );
}

/** P2-RCM-02/03: status, photos, live chat with the owner, rate or reopen after resolution. */
export function ComplaintScreen() { const { id } = usePage(); return <Frame title={useT().navComplaints}><ComplaintView id={id} /></Frame>; }
function ComplaintView({ id }: { id: string }) {
  const { s, t } = useTenant(), phone = usePhone(), pad = phone ? 16 : 20, [tick, setTick] = useState(0), [message, setMessage] = useState('');
  useEffect(() => {
    const again = () => setTick((n) => n + 1), a = watch('complaint_comments', 'complaint_id', id, again), b = watch('complaints', 'id', id, again, '*');
    return () => { a(); b(); };
  }, [id]);
  const q = useLoad(async () => {
    const [c, thread] = await Promise.all([
      row(db.from('complaints').select('*, complaint_attachments(file_key)').eq('id', id).single()),
      rows(db.from('complaint_comments').select('id, author_id, body, status_change, file_keys, created_at').eq('complaint_id', id).order('created_at')),
    ]);
    return { c: c!, thread };
  }, 'complaint:' + id, { tick });
  return (
    <Loaded of={q} retry={t.retry}>
      {({ c, thread }, reload) => {
        const chip = <Chip label={t.complaintStatus(c.status)} t={complaintTone(c.status)} />;
        const send = async () => { const body = message.trim(); if (!body) return; await s.api.post(`/resident/complaints/${id}/comments`, { body }); setMessage(''); await reload(); };
        return (
          <View style={{ flex: 1 }}>
            <ScrollView style={{ flex: 1 }} keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: pad, gap: 16 }}>
              <View style={{ gap: 4 }}>
                <Row gap={8}><View style={{ flex: 1 }}><T s={22} w={600} lh={1.3} h>{c.title}</T></View>{!phone && chip}</Row>{phone && chip}
                <T c={C.textMuted}>{`${t.complaintCategory(c.category)} · ${t.raisedOn(fmtDate(c.created_at))}`}</T>
                {c.description && <T style={{ marginTop: 8 }}>{c.description}</T>}
                {c.preferred_visit && <T style={{ marginTop: 4 }}>{`${t.preferredVisit}: ${c.preferred_visit}`}</T>}
                {c.complaint_attachments.filter((a: Rec) => isVoice(a.file_key)).map((a: Rec) => <View key={a.file_key} style={{ marginTop: 8 }}><StoredVoice words={t.voice} link={() => storedLink(s, a.file_key)} /></View>)}
                {c.complaint_attachments.some((a: Rec) => !isVoice(a.file_key)) && <Row wrap gap={8} style={{ marginTop: 8 }}>{c.complaint_attachments.filter((a: Rec) => !isVoice(a.file_key)).map((a: Rec, i: number) => <Btn key={a.file_key} kind="outlined" small icon="photo_outlined" label={String(i + 1)} onPress={() => openStored(s, a.file_key)} />)}</Row>}
                {c.rating != null && <T style={{ marginTop: 8 }}>{t.youRated(c.rating)}</T>}
              </View>
              <Steps status={c.status} />
              {c.status === 'RESOLVED' && <RateCard id={id} api={s.api} reload={reload} />}
              <View style={{ padding: 14, gap: 12, borderRadius: R.lg, backgroundColor: C.surfaceAlt }}>{!thread.length && <T c={C.textMuted}>{t.noMessages}</T>}{thread.map((m) => <Bubble key={m.id} m={m} mine={m.author_id === s.userId} />)}</View>
            </ScrollView>
            {c.status !== 'CLOSED' && (
              <Row gap={10} style={{ paddingHorizontal: pad, paddingTop: 4, paddingBottom: phone ? 10 : 16 }}>
                <View style={{ flex: 1 }}><Input testID="message" value={message} onChange={setMessage} placeholder={t.writeMessage} aria-label={t.writeMessage} enter={send} /></View>
                {phone ? <View style={{ borderRadius: 24, backgroundColor: C.primary }}><IconBtn testID="send" n="send" label={t.send} size={20} color="#fff" onPress={send} /></View> : <Btn testID="send" icon="send" label={t.send} onPress={send} />}
              </Row>
            )}
          </View>
        );
      }}
    </Loaded>
  );
}
function Bubble({ m, mine }: { m: Rec; mine: boolean }) {
  const t = useT();
  return (
    <View style={{ alignItems: mine ? 'flex-end' : 'flex-start', gap: 4 }}>
      <View style={{ maxWidth: 520, paddingHorizontal: 14, paddingVertical: 10, gap: 6, borderRadius: 16, backgroundColor: mine ? C.primary : C.surface }}><T c={mine ? '#fff' : C.text}>{m.body}</T>{m.status_change && <Chip label={t.complaintStatus(m.status_change)} t={complaintTone(m.status_change)} />}</View>
      <T s={11} c={C.textMuted}>{`${mine ? t.you : t.owner} · ${fmtDateTime(m.created_at)}`}</T>
    </View>
  );
}
type RateProps = { id: string; api: Rec; reload: () => Promise<void> };
/** P2-RCM-03. */
function RateCard({ id, api, reload }: RateProps) {
  const t = useT(), ask = async (fixed: boolean) => { if (await openDialog((close) => <Rate close={close} fixed={fixed} send={(b) => api.post(`/resident/complaints/${id}/rate`, b)} />)) await reload(); };
  return <Card pad={16} gap={10}><H2>{t.isItFixed}</H2><Btn icon="star_outline" label={t.yesFixed} onPress={() => ask(true)} /><Btn kind="outlined" icon="replay" label={t.notFixed} onPress={() => ask(false)} /></Card>;
}
function Rate({ close, fixed, send }: { close: (v?: unknown) => void; fixed: boolean; send: (b: Rec) => Promise<unknown> }) {
  const t = useT(), f = useForm({ feedback: '' }), [rating, setRating] = useState(5);
  return (
    <FormDialog title={fixed ? t.rateService : t.notFixed} saveLabel={t.submit} cancelLabel={t.cancel} close={close} f={f} save={() => send({ fixed, ...(fixed ? { rating } : {}), feedback: f.v.feedback.trim() })}>
      {fixed && <Row style={{ justifyContent: 'center' }}>{[1, 2, 3, 4, 5].map((i) => <Pressable key={i} testID={'star' + i} role="radio" aria-checked={i === rating} aria-label={`${i}/5`} onPress={() => setRating(i)} style={{ padding: 6 }}><Ic n={i <= rating ? 'star' : 'star_border'} size={32} color="#FFC107" /></Pressable>)}</Row>}
      <Field f={f} k="feedback" label={t.feedback} lines={3} />
    </FormDialog>
  );
}
/** Raised → Assigned → In progress → Resolved bar. */
function Steps({ status }: { status: string }) {
  const t = useT(), at = ({ ASSIGNED: 1, IN_PROGRESS: 2, RESOLVED: 3, CLOSED: 3 } as Record<string, number>)[status] ?? 0;
  return <Row gap={6}>{[t.stepRaised, t.stepAssigned, t.complaintStatus('IN_PROGRESS'), t.complaintStatus('RESOLVED')].map((l, i) => <View key={i} style={{ flex: 1, gap: 8 }}><View style={{ height: 5, borderRadius: 9, backgroundColor: i <= at ? C.primary : C.border }} /><T s={12} max={1} w={i === at ? 600 : 400} c={i <= at ? C.text : C.textMuted}>{l}</T></View>)}</Row>;
}
