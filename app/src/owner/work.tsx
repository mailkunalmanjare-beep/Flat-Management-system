// Port of admin_web/lib/screens/work_screens.dart: complaints, notices and the message log, reports.
import React, { useState } from 'react';
import { LANGUAGES, type Lang } from '../core/lang';
import { View } from 'react-native';
import { daysBetween, fmtDate, fmtDateTime, fmtPeriod, inr, isoDate, today } from '../core/format';
import { useLive } from '../core/live';
import type { Rec } from '../core/money';
import { api, db, row, rows } from '../core/session';
import { MIME, saveBytes } from '../device';
import { Btn, Card, ChoiceChip, Col, EmptyState, IconBtn, IconTile, Row, T } from '../ui/base';
import { PillTabs, Table } from '../ui/data';
import { Bind, Check, DateInput, Field, FormDialog, Input, Select, SelectField, useForm } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { addText, SpeakButton, StoredVoice, VoiceNote } from '../ui/voice';
import { isVoice, type Picked } from '../device';
import { C, R, usePhone } from '../ui/theme';
import { StatusChips } from './money';
import { allFlats, ask, complaintTone, Fact, Facts, fetched, Filter, Filters, FlatField, flatLabel, flatOptions, Frame, liveProperties, Load, messageTone, openStored, options, Page, PhoneActions, pickAndUpload, refreshCounts, required, Section, Status, speak, storedLink, t, upload, useActions, useOwner, write } from './ui';

const CATEGORIES = ['PLUMBING', 'ELECTRICAL', 'CARPENTRY', 'CLEANING', 'SECURITY', 'LIFT', 'PAINTING', 'APPLIANCE', 'OTHER'], PRIORITIES = ['LOW', 'MEDIUM', 'HIGH', 'URGENT'];
const whereOf = (c: Rec): string => (c.flats ? flatLabel(c.flats) : (c.properties?.name ?? '—'));

/** P1-CMP-01..04 with age; without a filter the ones still to do. */
export function ComplaintsScreen() {
  const { nav } = useOwner(), [status, setStatus] = useState<string | null>(null);
  const q = useLoad(() => { const x = db.from('complaints').select('*,flats(number,blocks(name)),properties(name)').is('deleted_at', null); return rows((status ? x.eq('status', status) : x.in('status', ['OPEN', 'IN_PROGRESS', 'REOPENED'])).order('created_at', { ascending: false }).limit(300)); }, 'complaints:' + status, { keep: true });
  const create = async () => { const flats = await fetched(allFlats); if (flats && (await openDialog((close) => <NewComplaint flats={flats} close={close} />))) { refreshCounts(); await q.reload(); } };
  return (
    <Frame title={t.navComplaints} actions={<Btn icon="add" label={t.newComplaint} onPress={() => void create()} />}>
      <Page>
        <StatusChips values={[null, 'OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED', 'REOPENED']} selected={status} onSelect={setStatus} />
        <Load of={q}>
          {(list) => !list.length ? <EmptyState icon="build_outlined" message={t.noComplaints} /> : (
            <Table phoneTrailing={5} flex={[4, 2, 2, 2, 2, 2]} columns={[t.title, t.flat, t.category, t.priority, t.age, t.status]} onRow={(i) => nav.push('/complaints/' + list[i].id)}
              rows={list.map((c) => [c.title, whereOf(c), t.enumLabel(c.category), <T c={['URGENT', 'HIGH'].includes(c.priority) ? C.danger : undefined}>{t.enumLabel(c.priority)}</T>, t.ageDays(Math.max(0, daysBetween(isoDate(new Date(c.created_at)), today()))), <Status s={c.status} tone={complaintTone} />])} />
          )}
        </Load>
      </Page>
    </Frame>
  );
}
function NewComplaint({ flats, close }: { flats: Rec[]; close: (v?: any) => void }) {
  const f = useForm({ flat: null, category: null, priority: 'MEDIUM', title: '', description: '', visit: '', photos: [] as { key: string; name: string }[] }), { photos } = f.v;
  const save = () => { const v = f.v; return api.post('/complaints', { flatId: v.flat, category: v.category, priority: v.priority, title: v.title.trim(), description: v.description, preferredVisit: v.visit, photoKeys: v.photos.map((p) => p.key) }); };
  return (
    <FormDialog title={t.newComplaint} close={close} f={f} save={save}>
      <FlatField f={f} flats={flats} /><SelectField f={f} k="category" label={t.category} options={options(CATEGORIES)} rule={required} /><SelectField f={f} k="priority" label={t.priority} options={options(PRIORITIES)} />
      <Field f={f} k="title" label={t.title} rule={required} /><Field f={f} k="description" label={t.description} lines={3} /><Field f={f} k="visit" label={t.preferredVisit} />
      <Row wrap gap={8}>
        {photos.map((p) => <ChoiceChip key={p.key} icon="close" label={p.name} onPress={() => f.set({ photos: photos.filter((x) => x !== p) })} />)}
        {photos.length < 5 && <Btn kind="outlined" small icon="add_a_photo_outlined" label={t.addPhoto} onPress={async () => { const x = await pickAndUpload('complaints', { images: true }); if (x) f.set({ photos: [...f.v.photos, x] }); }} />}
      </Row>
    </FormDialog>
  );
}
const NEXT: Record<string, string[]> = { OPEN: ['IN_PROGRESS', 'RESOLVED', 'CLOSED'], IN_PROGRESS: ['RESOLVED'], RESOLVED: ['CLOSED', 'REOPENED'], REOPENED: ['IN_PROGRESS', 'RESOLVED'] };
/** Details, photos, status change, and the thread (internal notes and the tenant's chat share one table; new lines appear by themselves). */
export function ComplaintScreen() {
  const { id } = usePage(), [tick, setTick] = useState(0);
  useLive('complaint_comments', 'complaint_id', id, () => setTick((n) => n + 1));
  const q = useLoad(async () => {
    const [c, thread, files] = await Promise.all([row(db.from('complaints').select('*,flats(number,blocks(name)),properties(name)').eq('id', id).single()), rows(db.from('complaint_comments').select().eq('complaint_id', id).order('created_at')), rows(db.from('complaint_attachments').select().eq('complaint_id', id))]);
    return { c: c!, thread, files };
  }, 'complaint:' + id, { keep: true, tick });
  return <Load of={q} title={t.navComplaints}>{(d, reload) => <ComplaintPage {...d} reload={reload} />}</Load>;
}
function ComplaintPage({ c, thread, files, reload }: { c: Rec; thread: Rec[]; files: Rec[]; reload: () => Promise<void> }) {
  const phone = usePhone(), [note, setNote] = useState(''), [internal, setInternal] = useState(true);
  const move = async (s: string) => { if (await openDialog((close) => <MoveTo id={c.id} s={s} close={close} />)) { refreshCounts(); await reload(); } };
  const actions = <>{(NEXT[c.status] ?? []).map((s) => <Btn key={s} kind="outlined" icon="arrow_forward" label={t.enumLabel(s)} onPress={() => void move(s)} />)}</>;
  const send = <Btn icon="send" label={t.send} onPress={async () => { if (!note.trim()) return; await api.post(`/complaints/${c.id}/comments`, { body: note.trim(), internal }); setNote(''); await reload(); }} />;
  return (
    <Frame title={c.title} actions={useActions(actions)}>
      <Page>
        <Card gap={12}>
          <Row gap={8}><View style={{ flex: 1 }}><T s={16} w={600}>{whereOf(c)}</T></View><Status s={c.status} tone={complaintTone} /></Row>
          <Facts><Fact label={t.category} value={t.enumLabel(c.category)} /><Fact label={t.priority} value={t.enumLabel(c.priority)} /><Fact label={t.raisedOn} value={fmtDateTime(c.created_at)} /><Fact label={t.preferredVisit} value={c.preferred_visit || '—'} /></Facts>
          {!!c.description && <T>{c.description}</T>}
          {files.filter((f) => isVoice(f.file_key)).map((f) => <StoredVoice key={f.file_key} words={t.voice} link={() => storedLink(f.file_key)} />)}
          {files.some((f) => !isVoice(f.file_key)) && <Row wrap gap={8}>{files.filter((f) => !isVoice(f.file_key)).map((f, i) => <Btn key={f.id ?? i} kind="outlined" small icon="image_outlined" label={`${t.photo} ${i + 1}`} onPress={() => openStored(f.file_key)} />)}</Row>}
        </Card>
        <PhoneActions>{actions}</PhoneActions>
        <Section title={t.thread} />
        {thread.map((m) => (
          <View key={m.id} style={{ padding: 12, gap: 4, borderRadius: R.md, borderWidth: 1, borderColor: m.internal ? 'transparent' : C.border, backgroundColor: m.internal ? C.warningSoft : C.surface }}>
            <T s={12} c={C.textMuted}>{[fmtDateTime(m.created_at), m.internal && t.internalNote, m.status_change && t.enumLabel(m.status_change)].filter(Boolean).join(' · ')}</T><T>{m.body}</T>
          </View>
        ))}
        <Card pad={16} gap={8}><Input testID="note" label={t.addNote} lines={3} value={note} onChange={setNote} />{phone ? <><Check on={internal} label={t.internalNoteHelp} onChange={setInternal} />{send}</> : <Row gap={12}><View style={{ flex: 1 }}><Check on={internal} label={t.internalNoteHelp} onChange={setInternal} /></View>{send}</Row>}</Card>
      </Page>
    </Frame>
  );
}
function MoveTo({ id, s, close }: { id: string; s: string; close: (v?: any) => void }) {
  const f = useForm({ note: '' });
  return <FormDialog title={t.changeStatusTo(t.enumLabel(s))} close={close} f={f} save={() => api.post(`/complaints/${id}/status`, { status: s, note: f.v.note })}><Field f={f} k="note" label={t.noteOptional} lines={3} /></FormDialog>;
}

/** P1-NOT-01/02/05/06 notices + message log. */
export function NoticesScreen() {
  const [tab, setTab] = useState(0);
  return <Frame title={t.navNotices}><Page><PillTabs labels={[t.navNotices, t.messageLog]} selected={tab} onSelect={setTab} />{tab ? <Messages /> : <Notices />}</Page></Frame>;
}
function Notices() {
  const phone = usePhone(), q = useLoad(() => rows(db.from('notices').select().is('deleted_at', null).order('created_at', { ascending: false }).limit(200)), 'notices', { keep: true });
  const publish = async () => {
    const r = await fetched(() => Promise.all([liveProperties(), allFlats()]));
    if (r && (await openDialog((close) => <NewNotice properties={r[0]} flats={r[1]} close={close} />))) await q.reload();
  };
  const remove = async (n: Rec) => { if ((await ask(t.removeNoticeConfirm, t.remove)) && (await write(() => api.delete('/notices/' + n.id)))) await q.reload(); };
  return (
    <Load of={q}>
      {(list) => (
        <Col gap={10}>
          <Btn icon="campaign_outlined" label={t.newNotice} style={{ alignSelf: phone ? 'stretch' : 'flex-end' }} onPress={() => void publish()} />{!list.length && <EmptyState icon="campaign_outlined" message={t.noNotices} />}
          {list.map((n) => <Card key={n.id} pad={16}><Row top gap={12}>{!phone && <IconTile n="campaign_outlined" />}<Col flex gap={4}><T s={16} w={600}>{n.title}</T><T s={13} c={C.textMuted}>{[fmtDateTime(n.published_at), ...[n.audience, ...(n.channels ?? [])].map((x) => t.enumLabel(x))].join(' · ')}</T>{!!n.body && <T>{n.body}</T>}{!!n.voice_key && <StoredVoice words={t.voice} link={() => storedLink(n.voice_key)} />}</Col><IconBtn n="delete_outline" label={t.remove} onPress={() => void remove(n)} /></Row></Card>)}
        </Col>
      )}
    </Load>
  );
}
function NewNotice({ properties, flats, close }: { properties: Rec[]; flats: Rec[]; close: (v?: any) => void }) {
  const [voice, setVoice] = useState<Picked | null>(null);
  const f = useForm({ title: '', message: '', audience: 'ALL', property: null as string | null, flats: [] as string[], channels: ['PUSH'] }), v = f.v, flip = (l: string[], x: string) => (l.includes(x) ? l.filter((y) => y !== x) : [...l, x]);
  const translate = async (to: Lang) => { const r = await api.post('/notices/translate', { title: f.v.title.trim(), body: f.v.message.trim(), to }); f.set({ title: r.title, message: r.body }); };
  const save = async () => { const x = f.v, voiceKey = voice ? await upload('notices', voice) : null; return api.post('/notices', { title: x.title.trim(), body: x.message.trim(), voiceKey, audience: x.audience, propertyId: x.audience === 'PROPERTY' ? x.property : null, flatIds: x.audience === 'FLATS' ? x.flats : [], channels: x.channels }); };
  return (
    <FormDialog title={t.newNotice} saveLabel={t.publish} width={560} close={close} f={f} save={save}>
      <Field f={f} k="title" label={t.title} rule={required} /><Field f={f} k="message" label={t.message} lines={5} rule={(x) => !x.trim() && !voice && t.required} />
      <Row wrap gap={8}><SpeakButton words={t.voice} toText={speak} onText={(s) => f.set({ message: addText(f.v.message, s) })} /><VoiceNote words={t.voice} value={voice} onChange={setVoice} /></Row>
      {!!(v.title.trim() || v.message.trim()) && <Col gap={6}><T s={13} w={500}>{t.translateTo}</T><Row wrap gap={8}>{LANGUAGES.map((l) => <Btn key={l.value} small kind="outlined" testID={'translate-' + l.value} label={l.label} onPress={() => translate(l.value)} />)}</Row><T s={13} c={C.textMuted}>{t.translateHelp}</T></Col>}
      <SelectField f={f} k="audience" label={t.audience} options={options(['ALL', 'PROPERTY', 'FLATS'])} />
      {v.audience === 'PROPERTY' && <SelectField f={f} k="property" label={t.property} options={properties.map((p) => ({ value: p.id, label: p.name }))} rule={required} />}
      {v.audience === 'FLATS' && <Bind f={f} k="flats" rule={(x) => !x.length && t.required}><Row wrap gap={6}>{flats.map((x) => <ChoiceChip key={x.id} label={flatLabel(x)} on={v.flats.includes(x.id)} onPress={() => f.set({ flats: flip(f.v.flats, x.id) })} />)}</Row>{f.err.flats && <T s={12} c={C.danger}>{f.err.flats}</T>}</Bind>}
      <T w={600}>{t.channels}</T><Row wrap gap={8}>{['PUSH', 'SMS', 'WHATSAPP'].map((x) => <ChoiceChip key={x} label={t.enumLabel(x)} on={v.channels.includes(x)} onPress={() => f.set({ channels: flip(f.v.channels, x) })} />)}</Row><T s={13} c={C.textMuted}>{t.channelsHelp}</T>
    </FormDialog>
  );
}
function Messages() {
  const q = useLoad(() => rows(db.from('message_logs').select().order('created_at', { ascending: false }).limit(300)), 'messages', { keep: true });
  return (
    <Load of={q}>
      {(list) => !list.length ? <EmptyState icon="sms_outlined" message={t.noMessages} /> : (
        <Table phoneTitle={2} phoneTrailing={4} flex={[3, 2, 3, 3, 2, 3]} columns={[t.date, t.channel, t.recipient, t.type, t.status, t.error]} rows={list.map((m) => [fmtDateTime(m.created_at), t.enumLabel(m.channel), m.recipient, m.template, <Status s={m.status} tone={messageTone} />, m.error ?? ''])} />
      )}
    </Load>
  );
}

const REPORTS = ['collection', 'dues', 'expenses', 'income-expense', 'ledger'];
/** P1-RPT-03/04: pick a report, see it, export the same data to PDF / Excel. */
export function ReportsScreen() {
  const { query } = usePage(), [name, setName] = useState(REPORTS.find((r) => r === query.r) ?? 'collection'), [from, setFrom] = useState(today().slice(0, 8) + '01'), [to, setTo] = useState(today()), [property, setProperty] = useState<string | null>(null), [flat, setFlat] = useState<string | null>(null);
  const ledger = name === 'ledger', params: Rec = { from, to, ...(ledger ? (flat ? { flatId: flat } : {}) : property ? { propertyId: property } : {}) };
  const lists = useLoad(async () => { const [properties, flats] = await Promise.all([liveProperties(), allFlats()]); return { properties, flats }; }, 'reportLists', { keep: true });
  const q = useLoad(async () => ({ r: ledger && !flat ? null : await api.get('/reports/' + name, params) }), `report:${name}:${JSON.stringify(params)}`, { keep: true });
  const save = async (format: 'xlsx' | 'pdf') => saveBytes(`${name}-${from}-${to}.${format}`, await api.getBytes('/reports/' + name, { ...params, format }), MIME[format], false);
  const word = (v: unknown, money: boolean) => { const s = String(v ?? ''); return v == null ? '' : money ? inr(v, true) : /^\d{4}-\d{2}-\d{2}$/.test(s) ? fmtDate(s) : /^\d{4}-\d{2}$/.test(s) ? fmtPeriod(s) : t.enumLabel(s); };
  return (
    <Frame title={t.navReports} actions={!(ledger && !flat) && <><Btn kind="outlined" icon="table_view_outlined" label={t.exportExcel} onPress={() => save('xlsx')} /><Btn kind="outlined" icon="picture_as_pdf_outlined" label={t.exportPdf} onPress={() => save('pdf')} /></>}>
      <Load of={lists}>
        {({ properties, flats }) => (
          <Page>
            <Row wrap gap={8}>{REPORTS.map((r) => <ChoiceChip key={r} label={t.reportName(r.replaceAll('-', '_'))} on={name === r} onPress={() => setName(r)} />)}</Row>
            <Filters>
              <Filter w={180} half><DateInput label={t.from} value={from} last={to} onChange={(v) => v && setFrom(v)} /></Filter><Filter w={180} half><DateInput label={t.to} value={to} first={from} onChange={(v) => v && setTo(v)} /></Filter>
              {ledger ? <Filter w={300}><Select label={t.flat} value={flat} onChange={setFlat} options={flatOptions(flats) as { value: string | null; label: string }[]} /></Filter> : <Filter w={220}><Select label={t.property} value={property} onChange={setProperty} options={[{ value: null, label: t.allProperties }, ...properties.map((p) => ({ value: p.id, label: p.name }))]} /></Filter>}
            </Filters>
            <Load of={q}>
              {({ r }) => !r ? <EmptyState icon="door_front_door_outlined" message={t.chooseFlatForLedger} /> : !r.rows.length ? <EmptyState icon="bar_chart_outlined" message={t.noReportRows} /> : (
                <Table columns={r.columns.map(t.reportColumn)} numeric={r.moneyColumns ?? []} rows={(r.rows as unknown[][]).map((x) => x.map((v, i) => word(v, (r.moneyColumns ?? []).includes(i))))} />
              )}
            </Load>
          </Page>
        )}
      </Load>
    </Frame>
  );
}
