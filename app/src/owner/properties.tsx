// Ports of admin_web/lib/screens/{properties_screen,property_screen}.dart and data/properties.dart (P1-PROP-01..09).
import React, { useEffect, useRef, useState } from 'react';
import { View } from 'react-native';
import { apiBase } from '../core/config';
import { inr, num } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, row, rows } from '../core/session';
import { openUrl, pickFile } from '../device';
import { Btn, Card, Chip, ChoiceChip, Col, EmptyState, IconBtn, Row, T, Tile } from '../ui/base';
import { PillTabs, Table } from '../ui/data';
import { Field, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { Dialog, MoreMenu, openDialog, toast } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { Pill } from '../ui/shell';
import { C, R, shadow, usePhone } from '../ui/theme';
import { AddFlats, numberingOf, planFlats } from './add_flats';
import { BuildingView, byNumber, FlatChip, flatStatusLabel, floorLabel, typeLabel, type Flat } from './building';
import { PhoneFlats } from './flats_phone';
import { pickPropertyPhoto, PropertyPhoto } from './property_photo';
import { ask, FieldRow, Filter, Filters, flatLabel, Frame, Load, Page, refreshCounts, required, t, useOwner, write } from './ui';

const TYPES = ['ROOM', '1RK', '1BHK', '2BHK', '3BHK', '4BHK', 'SHOP', 'OFFICE', 'OTHER'];
const ENTITY = 'id,name,address,city,state,pincode,photo_key,flats(status)';
export const occupiedOf = (p: Rec): [number, number] => [p.flats?.length ?? 0, (p.flats ?? []).filter((f: Rec) => f.status === 'OCCUPIED').length];

/** Height of the picture on a card. */
const PHOTO = 180;
/** P1-PROP-01/02: a tile per property. */
export function PropertiesScreen() {
  const { nav } = useOwner(), phone = usePhone(), q = useLoad(() => rows(db.from('properties').select(ENTITY).order('name')), 'properties', { keep: true });
  const edit = async (p?: Rec) => {
    const id = await openDialog<string>((close) => <PropertyDialog p={p} close={close} />);
    if (!id) return;
    if (p) return q.reload();
    nav.push(`/properties/${id}?add=1`); // a new property has no flats yet: straight to adding them
  };
  /** One tap on the card: choose a picture and it is there. */
  const addPhoto = async (p: Rec) => {
    const photoKey = await pickPropertyPhoto();
    if (!photoKey) return;
    await api.put('/properties/' + p.id, { ...Object.fromEntries(['name', 'address', 'city', 'state', 'pincode'].map((k) => [k, p[k] ?? ''])), photoKey });
    toast(t.saved); await q.reload();
  };
  return (
    <Frame title={t.propertiesTitle} actions={<Btn icon="add" label={t.addProperty} onPress={() => edit()} />}>
      <Load of={q}>
        {(list) => !list.length ? <EmptyState icon="apartment_outlined" message={t.noProperties} action={t.addProperty} onAction={() => edit()} /> : (
          <Page>
            <Row wrap gap={phone ? 12 : 20} style={{ alignItems: 'stretch' }}>
              {list.map((p) => (
                <View key={p.id} style={phone ? { width: '100%' } : { width: 320 }}>
                  <Card onPress={() => nav.push('/properties/' + p.id)} pad={0} style={{ flex: 1, overflow: 'hidden' }}>
                    <PropertyPhoto photo={p.photo_key} name={p.name} height={PHOTO} />
                    <Col gap={4} style={{ padding: 16 }}>
                      <T s={18} w={600} max={2}>{p.name}</T>{!!p.city && <Row gap={4}><Ic n="place_outlined" size={16} color={C.textMuted} /><T s={13} c={C.textMuted} max={1} style={{ flexShrink: 1 }}>{p.city}</T></Row>}<T s={13} c={C.textMuted}>{t.flatsSummary(...occupiedOf(p))}</T>
                    </Col>
                  </Card>
                  {!p.photo_key && <View style={{ position: 'absolute', left: 0, right: 0, top: PHOTO - 50, alignItems: 'center', pointerEvents: 'box-none' }}><Btn kind="outlined" small icon="add_a_photo_outlined" label={t.addPhoto} testID={'addPhoto-' + p.id} style={{ borderColor: C.primaryMuted }} onPress={() => addPhoto(p)} /></View>}
                  <View style={{ position: 'absolute', right: 10, top: 10, borderRadius: 22, backgroundColor: C.surface, boxShadow: shadow.menu }}><IconBtn n="edit_outlined" label={t.editProperty} onPress={() => edit(p)} /></View>
                </View>
              ))}
            </Row>
          </Page>
        )}
      </Load>
    </Frame>
  );
}
/** Closes with the property's id. */
function PropertyDialog({ p, close }: { p?: Rec; close: (id?: string) => void }) {
  const phone = usePhone(), f = useForm({ name: p?.name ?? '', address: p?.address ?? '', city: p?.city ?? '', state: p?.state ?? '', pincode: p?.pincode ?? '', photoKey: p?.photo_key ?? '' }), [more, setMore] = useState(!!p || !phone); // a new one on a phone: only the name is needed
  const save = async () => {
    if (!f.ok()) return;
    const body = Object.fromEntries(Object.entries(f.v).map(([k, v]) => [k, v.trim()])), id = p ? (await api.put('/properties/' + p.id, body), p.id) : (await api.post('/properties', body)).id;
    refreshCounts(); close(id);
  };
  const choose = async () => { const photoKey = await pickPropertyPhoto(); if (photoKey) f.set({ photoKey }); };
  const archive = async () => { if ((await ask(t.archivePropertyConfirm, t.archive)) && (await write(() => api.delete('/properties/' + p!.id)))) close(p!.id); };
  return (
    <Dialog title={p ? t.editProperty : t.addProperty} width={440} close={() => close()} actions={[...(p ? [{ label: t.archive, kind: 'text' as const, danger: true, onPress: archive }] : []), { label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.save, testID: 'save', onPress: save }]}>
      <Col gap={14}>
        <Col gap={8}>
          <PropertyPhoto photo={f.v.photoKey} name={f.v.name} height={170} style={{ borderRadius: R.md }} />
          <Row wrap gap={8}><Btn kind="outlined" small icon="add_a_photo_outlined" testID="choosePhoto" label={f.v.photoKey ? t.changePhoto : t.addPhoto} onPress={choose} />{!!f.v.photoKey && <Btn kind="text" small label={t.remove} testID="removePhoto" onPress={() => f.set({ photoKey: '' })} />}</Row>
        </Col>
        <Field f={f} k="name" icon="apartment_outlined" label={t.propertyName} rule={required} />
        {!more ? <Btn kind="text" icon="add" label={t.moreDetails} style={{ alignSelf: 'flex-start' }} onPress={() => setMore(true)} /> : <><Field f={f} k="address" label={t.address} /><FieldRow gap={16}><Field f={f} k="city" label={t.city} /><Field f={f} k="state" label={t.state} /></FieldRow>
        <Field f={f} k="pincode" label={t.pincode} inputMode="numeric" rule={(v) => !!v.trim() && !/^[1-9]\d{5}$/.test(v.trim()) && t.invalidPincode} /></>}
      </Col>
    </Dialog>
  );
}

/** Flats the organization has and may have (max null = unlimited). */
async function planRoom() {
  const org = await row(db.from('organizations').select('plan_code').single());
  const [plan, used] = await Promise.all([row(db.from('plans').select('max_flats').eq('code', org!.plan_code).single()), db.from('flats').select('id', { count: 'exact', head: true }).is('deleted_at', null)]);
  if (used.error) throw used.error;
  return { used: used.count ?? 0, max: plan!.max_flats as number | null };
}
async function loadProperty(id: string) {
  const [property, blocks, flats, balances, people] = await Promise.all([
    row(db.from('properties').select(ENTITY).eq('id', id).single()), rows(db.from('blocks').select('id,name').eq('property_id', id).order('name')),
    rows(db.from('flats').select('id,block_id,number,floor,type,area_sqft,status').eq('property_id', id).order('number')), rows(db.from('v_flat_balance').select('flat_id,due,overdue').eq('property_id', id)),
    rows(db.from('occupants').select('flat_id,name,kind,flats!inner(property_id)').eq('flats.property_id', id).eq('status', 'ACTIVE').neq('kind', 'FAMILY').is('deleted_at', null).order('created_at')),
  ]);
  const dues = new Map(balances.map((b) => [b.flat_id, b]));
  return {
    property: property!, blocks,
    flats: flats.map((f): Flat => ({ ...(f as any), due: num(dues.get(f.id)?.due), overdue: num(dues.get(f.id)?.overdue), occupant: people.find((o) => o.flat_id === f.id)?.name ?? null, leaseMissing: f.status !== 'OCCUPIED' && people.some((o) => o.flat_id === f.id && o.kind === 'TENANT') })),
  };
}
type Loaded = Awaited<ReturnType<typeof loadProperty>>;
const message = (title: string, text: string) => openDialog((close) => <Dialog small title={title} close={() => close()} actions={[{ label: t.ok, onPress: () => close() }]}>{text}</Dialog>);

/** P1-PROP-03..06, 09: each block drawn as a building. */
export function PropertyScreen() {
  const { nav } = useOwner(), { id, query } = usePage(), phone = usePhone(), [block, setBlock] = useState<string | null>(null), [type, setType] = useState<string | null>(null), [tab, setTab] = useState(0), asked = useRef(false);
  const q = useLoad(() => loadProperty(id), 'property:' + id, { keep: true }), { reload } = q;
  const changed = async (f: () => Promise<unknown>) => { if (await write(f)) await reload(); };
  const editFlat = async (blocks: Rec[], flat?: Flat, start?: Partial<Flat>) => { if (await openDialog((close) => <FlatDialog propertyId={id} blocks={blocks} flat={flat} start={start} blockId={block} close={close} />)) await reload(); };
  const importFlats = async () => { if (await openDialog<boolean>((close) => <ImportFlats propertyId={id} close={close} />)) await reload(); };
  /** A building = a block, or the flats without one. */
  const buildings = ({ property, blocks, flats }: Loaded) => {
    const loose = flats.filter((f) => !f.block_id);
    return [...blocks.map((b) => ({ id: b.id as string | null, name: b.name as string, flats: flats.filter((f) => f.block_id === b.id) })), ...(loose.length ? [{ id: null, name: blocks.length ? t.noBlock : (property.name as string), flats: loose }] : [])];
  };
  const build = async (mode: 'new' | 'wing' | 'floor', d: Loaded, on?: ReturnType<typeof buildings>[number]) => {
    const r = await openDialog<string>((close) => <AddFlats title={mode === 'floor' ? t.addFloorTo(on!.id || !d.blocks.length ? on!.name : t.looseFlats) : mode === 'wing' ? t.addWing : `${t.addFlats} · ${d.property.name}`} mode={mode} had={on?.flats ?? []} wings={d.blocks.map((b) => b.name)} planRoom={planRoom} save={(b) => api.post(`/properties/${id}/flats/bulk`, { blockId: on?.id ?? null, ...b })} close={close} />);
    if (r === 'saved') { refreshCounts(); await reload(); }
    if (r === 'excel') await importFlats();
  };
  /** The next free number on that floor, like its neighbours. */
  const addFlatOn = (d: Loaded, b: ReturnType<typeof buildings>[number], floor: number) => {
    const type = b.flats.filter((f) => f.floor === floor).sort(byNumber).pop()?.type ?? '2BHK', [next] = planFlats({ [floor]: [{ type }] }, b.flats.map((f) => f.number), numberingOf(b.flats));
    return editFlat(d.blocks, undefined, { ...next, block_id: b.id });
  };
  /** An empty property: straight to its building. Otherwise ask what to add. */
  const addFlats = async (d: Loaded) => {
    const all = buildings(d);
    if (!all.length) return build('new', d);
    const what = await openDialog<() => unknown>((close) => (
      <Dialog small title={t.whatToAdd} close={() => close()}>
        <View>
          {all.map((b) => <Tile key={String(b.id)} icon="layers" title={all.length < 2 ? t.addFloor : t.addFloorTo(b.id ? b.name : t.looseFlats)} sub={t.addFloorHelp} onPress={() => close(() => build('floor', d, b))} />)}
          <Tile icon="door_front_door_outlined" title={t.addOneFlat} sub={t.addOneFlatHelp} onPress={() => close(() => editFlat(d.blocks))} />
          <Tile icon="apartment_outlined" title={t.addWing} sub={t.addWingHelp} onPress={() => close(() => build('wing', d))} />
          <Tile icon="upload_file" title={t.importFlats} sub={t.importFlatsHelp} onPress={() => close(() => importFlats())} />
        </View>
      </Dialog>
    ));
    await what?.();
  };
  useEffect(() => {
    if (query.add !== '1' || !q.data || asked.current) return;
    asked.current = true;
    const here = nav.full;
    void addFlats(q.data).then(() => nav.full === here && nav.replace('/properties/' + id)); // drop ?add=1, so a refresh doesn't reopen the form
  }, [q.data]); // eslint-disable-line react-hooks/exhaustive-deps
  const blockName = async (title: string, initial = '') => { const v = (await openDialog<string>((close) => <BlockName title={title} initial={initial} close={close} />))?.trim(); return v && v !== initial ? v : null; };
  const rename = async (b: Rec) => { const name = await blockName(t.renameBlock, b.name); if (name) await changed(() => api.put('/blocks/' + b.id, { name })); };
  const occupied = (l: Flat[]) => l.filter((f) => f.status === 'OCCUPIED').map((f) => f.number).sort();
  /** The block goes with its flats; flats with a tenant stop it (the server checks the same), so say which. */
  const deleteBlock = async (b: Rec, inside: Flat[]) => {
    const busy = occupied(inside);
    if (busy.length) return message(t.deleteBlock, t.blockHasTenants(b.name, busy.join(', ')));
    if (!(await ask(inside.length ? t.deleteBlockAndFlatsConfirm(b.name, inside.length) : t.deleteBlockConfirm(b.name), t.delete))) return;
    await changed(async () => { await api.delete('/blocks/' + b.id); setBlock((x) => (x === b.id ? null : x)); });
  };
  /** A floor, or the flats outside any block: they go one by one. */
  const deleteAll = async (name: string, inside: Flat[]) => {
    const busy = occupied(inside);
    if (busy.length) return message(t.deleteAllFlats, t.blockHasTenants(name, busy.join(', ')));
    if (!(await ask(t.deleteAllFlatsConfirm(inside.length), t.delete))) return;
    await write(async () => { for (const f of inside) await api.delete('/flats/' + f.id); });
    await reload();
  };
  const deleteFlat = async (f: Flat) => { if (await ask(t.deleteFlatConfirm(f.number), t.delete)) await changed(() => api.delete('/flats/' + f.id)); };
  const matches = (f: Flat) => (!type || f.type === type) && (tab === 1 ? f.status === 'VACANT' : tab === 2 ? f.status === 'OCCUPIED' : tab === 3 ? f.status !== 'VACANT' && f.due > 0 : true);
  const d = q.data;
  return (
    <Frame title={d?.property.name ?? t.propertiesTitle} actions={d && <Btn icon="add" label={t.addFlats} onPress={() => void addFlats(d)} />}>
      <Load of={q}>
        {(d) => {
          const { blocks, flats } = d, all = buildings(d), types = TYPES.filter((x) => flats.some((f) => f.type === x));
          const view = { matches, onOpen: (f: Flat) => nav.push('/flats/' + f.id), onEditFlat: (f: Flat) => void editFlat(blocks, f), onDeleteFlat: deleteFlat };
          if (!flats.length && !blocks.length) return <EmptyState icon="door_front_door_outlined" message={t.noFlats} action={t.addFlats} onAction={() => void addFlats(d)} />;
          return (
            <Page>
              {!!d.property.photo_key && <PropertyPhoto photo={d.property.photo_key} name={d.property.name} height={phone ? 190 : 260} style={{ borderRadius: R.card }} />}
              <Row wrap gap={12}>
                {blocks.length > 0 && <Row wrap gap={8}><ChoiceChip label={t.allBlocks} on={!block} onPress={() => setBlock(null)} />{blocks.map((b) => <ChoiceChip key={b.id} label={b.name} on={block === b.id} onPress={() => setBlock(b.id)} />)}</Row>}
                <PillTabs labels={[t.all, t.statusVacant, t.statusOccupied, t.filterDue]} selected={tab} onSelect={setTab} />
                {types.length > 1 && <Pill h={phone ? 48 : 38} label={type ? typeLabel(type) : t.allTypes} items={[{ label: t.allTypes, on: !type, onPress: () => setType(null) }, ...types.map((x) => ({ label: typeLabel(x), on: x === type, onPress: () => setType(x) }))]} />}
              </Row>
              {all.filter((b) => !block || b.id === block).map((b) => (
                <BuildingView key={String(b.id)} title={b.name} flats={b.flats} {...view} onAddFloor={() => build('floor', d, b)} onAddFlat={(floor) => addFlatOn(d, b, floor)} onDeleteFloor={(floor) => deleteAll(floorLabel(floor), b.flats.filter((f) => f.floor === floor))}
                  {...(b.id ? { onRenameBlock: () => rename(b), onDeleteBlock: () => deleteBlock(b, b.flats) } : { onDeleteAll: () => deleteAll(b.name, b.flats) })} />
              ))}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
function BlockName({ title, initial, close }: { title: string; initial: string; close: (v?: string) => void }) {
  const f = useForm({ blockName: initial }), go = () => close(f.v.blockName);
  return <Dialog small title={title} width={360} close={() => close()} actions={[{ label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.save, testID: 'save', onPress: go }]}><Field f={f} k="blockName" label={t.blockName} maxLength={40} autoFocus enter={go} /></Dialog>;
}
/** Closes with 'saved' or 'archived'. */
export function FlatDialog({ propertyId, blocks, flat, start, blockId = null, close }: { propertyId: string; blocks: Rec[]; flat?: Flat; /** Filled in for a new flat. */ start?: Partial<Flat>; blockId?: string | null; close: (v?: 'saved' | 'archived') => void }) {
  const f = useForm({ number: (flat ?? start)?.number ?? '', block: start ? (start.block_id ?? null) : (flat?.block_id ?? blockId), type: (flat ?? start)?.type ?? '2BHK', floor: (flat ?? start)?.floor?.toString() ?? '', area: flat?.area_sqft == null ? '' : String(num(flat.area_sqft)), status: flat?.status ?? 'VACANT' }), occupied = flat?.status === 'OCCUPIED';
  const save = async () => {
    if (!f.ok()) return;
    const v = f.v, body = { propertyId, blockId: v.block, number: v.number.trim(), floor: v.floor.trim() ? +v.floor : null, type: v.type, areaSqft: v.area.trim() ? +v.area : null, ...(flat ? { status: v.status } : {}) };
    await (flat ? api.put('/flats/' + flat.id, body) : api.post('/flats', body));
    refreshCounts(); close('saved');
  };
  const archive = async () => { if ((await ask(t.archiveFlatConfirm(flat!.number), t.archive)) && (await write(() => api.delete('/flats/' + flat!.id)))) close('archived'); };
  return (
    <Dialog title={flat ? t.editFlat : t.addFlat} width={440} close={() => close()} actions={[...(flat ? [{ label: t.archive, kind: 'text' as const, danger: true, onPress: archive }] : []), { label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.save, testID: 'save', onPress: save }]}>
      <Col gap={14}>
        <Field f={f} k="number" label={t.flatNumber} placeholder="A-101" autoFocus={!flat} rule={required} />
        {blocks.length > 0 && <SelectField f={f} k="block" label={t.blockName} options={[{ value: null, label: t.noBlock }, ...blocks.map((b) => ({ value: b.id, label: b.name }))]} />}
        <FieldRow gap={16}><SelectField f={f} k="type" label={t.flatType} options={TYPES.map((x) => ({ value: x, label: typeLabel(x) }))} /><Field f={f} k="floor" label={t.floor} help={t.floorHelp} inputMode="text" rule={(v) => !!v.trim() && !/^-?\d{1,3}$/.test(v.trim()) && t.invalidNumber} /></FieldRow>
        {flat && <Field f={f} k="area" label={t.area} inputMode="decimal" rule={(v) => !!v.trim() && !(+v > 0) && t.invalidNumber} />}
        {flat && <SelectField f={f} k="status" label={t.status} off={occupied} options={(occupied ? ['OCCUPIED'] : ['VACANT', 'MAINTENANCE']).map((x) => ({ value: x, label: flatStatusLabel(x) }))} />}
      </Col>
    </Dialog>
  );
}
/** P1-PROP-07: upload the Excel template; shows how many flats were added and why rows were skipped. Closes with true when some were. */
function ImportFlats({ propertyId, close }: { propertyId: string; close: (v?: boolean) => void }) {
  const [r, setR] = useState<Rec | null>(null), done = () => close((r?.created ?? 0) > 0);
  const pick = async () => { const f = await pickFile('.xlsx'); if (f) { setR(await api.postFile(`/properties/${propertyId}/flats/import`, f.name, f.bytes)); refreshCounts(); } };
  return (
    <Dialog title={t.importFlats} width={520} close={done} actions={[{ label: t.close, kind: 'text', onPress: done }, { label: t.chooseFile, onPress: pick }]}>
      <Col gap={10}>
        <T>{t.importHelp}</T><Btn kind="text" icon="download_outlined" label={t.downloadTemplate} style={{ alignSelf: 'flex-start' }} onPress={() => openUrl(apiBase + '/flats/import-template')} />
        {r && <Chip label={t.importDone(r.created)} t={r.created > 0 ? 'success' : 'neutral'} />}
        {r?.errors.map((e: Rec, i: number) => <Tile key={i} dense lead={<Ic n="error_outline" color={C.danger} />} title={`${t.importRowError(e.row)}${e.number ? ' · ' + e.number : ''}`} sub={e.message} />)}
      </Col>
    </Dialog>
  );
}

/** Every flat of every property in one table, with tabs and a search box. */
export function FlatsScreen() {
  const { nav } = useOwner(), phone = usePhone(), [tab, setTab] = useState(0), f = useForm({ find: '' });
  const q = useLoad(async () => {
    const [flats, people, balances] = await Promise.all([
      rows(db.from('flats').select('id,number,type,status,properties(name),blocks(name)').is('deleted_at', null).order('number')), rows(db.from('occupants').select('flat_id,name,kind').eq('status', 'ACTIVE').is('deleted_at', null)), rows(db.from('v_flat_balance').select('flat_id,due,overdue')),
    ]);
    const dues = new Map(balances.map((b) => [b.flat_id, b]));
    return flats.map((x): Rec => { const in_ = people.filter((o) => o.flat_id === x.id); return { ...x, tenant: (in_.find((o) => o.kind === 'TENANT') ?? in_[0])?.name ?? null, occupant: in_.map((o) => o.name).join(', ') || null, leaseMissing: x.status !== 'OCCUPIED' && in_.some((o) => o.kind === 'TENANT'), due: num(dues.get(x.id)?.due), overdue: num(dues.get(x.id)?.overdue) }; });
  }, 'flats', { keep: true });
  /** Add flats belongs to one property: ask which only when there is a choice. */
  const add = async () => {
    const list = await rows(db.from('properties').select('id,name').is('deleted_at', null).order('name'));
    if (!list.length) return nav.go('/properties');
    const id = list.length === 1 ? list[0].id : await openDialog<string>((close) => <Dialog small title={t.chooseProperty} close={() => close()}><View>{list.map((p) => <Tile key={p.id} title={p.name} onPress={() => close(p.id)} />)}</View></Dialog>);
    if (id) nav.push(`/properties/${id}?add=1`);
  };
  const start = () => void add().catch(() => toast(t.genericError));
  if (phone) return <Frame title={t.navFlats} actions={<Btn icon="add" label={t.addFlats} onPress={start} />}><Load of={q}>{(all) => <PhoneFlats all={all} reload={q.reload} add={start} />}</Load></Frame>;
  return (
    <Frame title={t.navFlats} subtitle={q.data && t.flatsCount(q.data.length, q.data.filter((x) => x.status === 'OCCUPIED').length)} actions={<Btn icon="add" label={t.addFlats} onPress={start} />}>
      <Load of={q}>
        {(all) => {
          const find = f.v.find.trim().toLowerCase(), list = all.filter((x) => (tab === 0 || (tab === 1) === (x.status === 'OCCUPIED')) && (!find || `${flatLabel(x)} ${x.properties?.name} ${x.occupant ?? ''}`.toLowerCase().includes(find)));
          return (
            <Page>
              <Filters><PillTabs labels={[t.all, t.statusOccupied, t.statusVacant]} selected={tab} onSelect={setTab} /><Filter w={280}><Field f={f} k="find" placeholder={t.searchFlatsHint} /></Filter></Filters>
              {!list.length ? <EmptyState icon="door_front_door_outlined" message={t.noFlatsFound} action={t.navProperties} onAction={() => nav.go('/properties')} /> : (
                <Table phoneTrailing={5} columns={[t.flatNumber, t.property, t.flatType, t.occupant, t.dueColumn, t.status]} numeric={[4]} flex={[2, 3, 2, 3, 2, 2]} onRow={(i) => nav.push('/flats/' + list[i].id)}
                  rows={list.map((x) => [<T w={600}>{flatLabel(x)}</T>, x.properties?.name ?? '—', x.type, x.occupant ?? '—', <T w={600} c={x.overdue > 0 ? C.danger : x.due > 0 ? C.warning : C.success}>{x.status === 'VACANT' ? '—' : x.due > 0 ? inr(x.due) : '✓'}</T>, <FlatChip status={x.status} leaseMissing={x.leaseMissing} />])} />
              )}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
