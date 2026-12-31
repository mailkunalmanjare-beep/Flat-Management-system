// P1-OCC-12: the owner photographs the room when a tenant comes and when they leave.
import React, { useRef, useState } from 'react';
import { fmtDate } from '../core/format';
import { api, db, row, rows } from '../core/session';
import { pickPhoto, type Picked } from '../device';
import { Card, Col, IconTile, Initials, Row, T } from '../ui/base';
import { Art } from '../ui/art';
import { useLoad } from '../ui/loaded';
import { useMounted } from '../ui/overlay';
import { keepPicture, RoomGrid, type Shot, type Stage } from '../ui/room';
import { usePage } from '../ui/routes';
import { C } from '../ui/theme';
import { ask, flatLabel, Frame, Load, openStored, Page, storedLink, t, upload } from './ui';

export const roomWords = () => ({ came: t.roomIn, left: t.roomOut, none: t.roomNone, add: t.addPhoto, remove: t.remove, again: t.roomAgain, place: t.roomPlace });
const load = async (id: string) => {
  const [lease, shots] = await Promise.all([row(db.from('leases').select('id,start_date,ended_on,occupants(name),flats(number,blocks(name),properties(name))').eq('id', id).single()), rows<Shot>(db.from('room_photos').select('id,stage,place,file_key,created_at').eq('lease_id', id).order('created_at'))]);
  return { lease: lease!, shots };
};
export function RoomPhotosScreen() {
  const { id } = usePage(), q = useLoad(() => load(id), 'room:' + id, { keep: true });
  return <Load of={q} title={t.roomPhotos}>{(d, reload) => <Room d={d} reload={reload} />}</Load>;
}
type Waiting = Shot & { photo: Picked };
function Room({ d, reload }: { d: Awaited<ReturnType<typeof load>>; reload: () => Promise<void> }) {
  const [waiting, setWaiting] = useState<Waiting[]>([]), n = useRef(0), here = useMounted(), { lease } = d;
  /** The photo shows at once and is sent behind it, so the owner can go on to the next place. */
  const send = async (w: Waiting) => {
    setWaiting((l) => [...l.filter((x) => x.id !== w.id), { ...w, failed: false }]);
    try {
      const key = await upload('rooms', w.photo);
      if (w.uri) keepPicture(key, w.uri);
      await api.post(`/leases/${lease.id}/room-photos`, { stage: w.stage, place: w.place, fileKey: key });
      await reload();
      if (here.current) setWaiting((l) => l.filter((x) => x.id !== w.id));
    } catch { if (here.current) setWaiting((l) => l.map((x) => (x.id === w.id ? { ...x, failed: true } : x))); }
  };
  const add = async (stage: Stage, place: string) => { const photo = await pickPhoto(false); if (photo) void send({ id: 'new' + ++n.current, stage, place, uri: photo.uri, photo }); };
  const remove = async (s: Shot) => {
    if (!s.file_key) return setWaiting((l) => l.filter((x) => x.id !== s.id));
    if (await ask(t.roomRemove, t.remove)) { await api.delete('/room-photos/' + s.id); await reload(); }
  };
  const shots = [...d.shots, ...waiting], count = (x: Stage) => shots.filter((s) => s.stage === x).length, name = lease.occupants?.name ?? '';
  return (
    <Frame title={t.roomPhotos}>
      <Page>
        <Card gap={12}>
          <Row gap={12}><Initials name={name} size={44} /><Col flex><T s={16} w={600}>{name}</T><T s={13} c={C.textMuted}>{[flatLabel(lease.flats), lease.flats?.properties?.name, fmtDate(lease.start_date) + (lease.ended_on ? ` – ${fmtDate(lease.ended_on)}` : '')].filter(Boolean).join(' · ')}</T></Col></Row>
          <Row gap={12}><Art pic="roomphotos" size={88} /><T c={C.textSecondary} style={{ flex: 1 }}>{t.roomHelp}</T></Row>
          <Row wrap gap={16}><T s={13} w={500} c={C.primaryDark}>{`${t.roomIn}: ${t.roomCount(count('IN'))}`}</T><T s={13} w={500} c={C.warning}>{`${t.roomOut}: ${t.roomCount(count('OUT'))}`}</T></Row>
        </Card>
        <RoomGrid shots={shots} words={roomWords()} link={storedLink} open={openStored} add={add} remove={remove} again={(s) => send(s as Waiting)} />
        <Row gap={10}><IconTile n="info_outline" size={36} /><T s={13} c={C.textMuted} style={{ flex: 1 }}>{t.roomTenantSees}</T></Row>
      </Page>
    </Frame>
  );
}
