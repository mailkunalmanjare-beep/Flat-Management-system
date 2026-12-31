// P1-OCC-12 room photos: every place of the room with two sides, how it was when the tenant came and how it was when they left.
import React, { useEffect, useState } from 'react';
import { ActivityIndicator, Image, Pressable, View } from 'react-native';
import { fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { Card, Col, IconTile, Row, T } from './base';
import { Ic } from './icons';
import { act } from './overlay';
import { C, R } from './theme';

export const PLACES: [string, string][] = [['WALLS', 'format_paint'], ['FLOOR', 'grid_on'], ['DOOR', 'sensor_door'], ['WINDOW', 'window'], ['FAN', 'air'], ['LIGHTS', 'lightbulb_outline'], ['KITCHEN', 'kitchen'], ['TAPS', 'water_drop'], ['BATHROOM', 'bathtub'], ['OTHER', 'photo_camera']];
export type Stage = 'IN' | 'OUT';
/** A stored photo, or one that is still being sent (`uri`, and `failed` when it did not arrive). */
export type Shot = { id: string; stage: Stage; place: string; file_key?: string; created_at?: string; uri?: string; failed?: boolean };
export type RoomWords = { came: string; left: string; none: string; add: string; remove: string; again: string; place: (v: string) => string };

/** Signed links last 15 minutes; one that is used again keeps the picture from blinking. */
const links = new Map<string, { url: string; until: number }>();
export const keepPicture = (key: string, url: string) => links.set(key, { url, until: Infinity });
const known = (key?: string) => { const l = key ? links.get(key) : undefined; return l && l.until > Date.now() ? l.url : undefined; };
function Picture({ s, label, link }: { s: Shot; label: string; link: (key: string) => Promise<string> }) {
  const [url, setUrl] = useState(s.uri ?? known(s.file_key));
  useEffect(() => {
    let here = true;
    if (!url && s.file_key) link(s.file_key).then((u) => { links.set(s.file_key!, { url: u, until: Date.now() + 12 * 60000 }); if (here) setUrl(u); }, () => {});
    return () => { here = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps
  return url ? <Image source={{ uri: url }} accessibilityLabel={label} resizeMode="cover" style={{ width: '100%', height: '100%' }} /> : <Ic n="image_outlined" size={32} color={C.primaryMuted} />;
}
type Props = { shots: Shot[]; words: RoomWords; link: (key: string) => Promise<string>; open: (key: string) => unknown; /** Without these the photos can only be looked at. */ add?: (stage: Stage, place: string) => unknown; remove?: (s: Shot) => unknown; again?: (s: Shot) => unknown };
export function RoomGrid({ shots, words, link, open, add, remove, again }: Props) {
  const round = { width: 34, height: 34, borderRadius: 17, alignItems: 'center', justifyContent: 'center', backgroundColor: 'rgba(20,24,33,0.6)' } as const;
  const side = (stage: Stage, place: string) => {
    const mine = shots.filter((s) => s.stage === stage && s.place === place), title = stage === 'IN' ? words.came : words.left, name = `${words.place(place)}, ${title}`;
    return (
      <Col flex gap={8}>
        <T s={13} w={500} c={stage === 'IN' ? C.primaryDark : C.warning}>{title}</T>
        {mine.map((s) => (
          <Col key={s.id} gap={4}>
            <View style={{ height: 130, borderRadius: R.md, overflow: 'hidden', backgroundColor: C.primarySoft }}>
              <Pressable role="button" testID={'shot-' + s.id} aria-label={name} disabled={!s.file_key} onPress={() => void act(() => open(s.file_key!))} style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}><Picture s={s} label={name} link={link} /></Pressable>
              {!s.file_key && !s.failed && <View testID="sending" style={{ position: 'absolute', left: 8, bottom: 8, ...round }}><ActivityIndicator color="#fff" size="small" /></View>}
              {remove && (s.file_key || s.failed) && <Pressable role="button" testID={'removeShot-' + s.id} aria-label={`${words.remove}: ${name}`} hitSlop={8} onPress={() => void act(() => remove(s))} style={{ position: 'absolute', right: 6, top: 6, ...round }}><Ic n="close" size={18} color="#fff" /></Pressable>}
            </View>
            {s.failed ? <T s={13} w={500} c={C.danger} onPress={() => again?.(s)}>{words.again}</T> : !!s.created_at && <T s={12} c={C.textMuted}>{fmtDate(s.created_at)}</T>}
          </Col>
        ))}
        {add ? (
          <Pressable role="button" testID={`add-${stage}-${place}`} aria-label={`${words.add}: ${name}`} onPress={() => void act(() => add(stage, place))} style={({ pressed }) => ({ height: mine.length ? 48 : 130, borderRadius: R.md, borderWidth: 1.5, borderStyle: 'dashed', borderColor: C.inputBorder, alignItems: 'center', justifyContent: 'center', flexDirection: mine.length ? 'row' : 'column', gap: 6, backgroundColor: pressed ? C.primarySoft : C.surface })}>
            <Ic n="photo_camera" size={mine.length ? 20 : 28} color={C.primary} /><T s={13} w={500} c={C.primary}>{words.add}</T>
          </Pressable>
        ) : !mine.length && <View style={{ height: 130, borderRadius: R.md, backgroundColor: C.surfaceAlt, alignItems: 'center', justifyContent: 'center' }}><T s={13} c={C.textMuted}>{words.none}</T></View>}
      </Col>
    );
  };
  return (
    <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 14 }}>
      {PLACES.filter(([p]) => add || shots.some((s) => s.place === p)).map(([p, icon]) => (
        <View key={p} testID={'place-' + p} style={{ flexGrow: 1, flexBasis: 300, maxWidth: 560 }}>
          <Card pad={14} gap={12}><Row gap={10}><IconTile n={icon} size={36} t={shots.some((s) => s.place === p) ? 'success' : undefined} /><T s={16} w={600}>{words.place(p)}</T></Row><Row top gap={12}>{side('IN', p)}{side('OUT', p)}</Row></Card>
        </View>
      ))}
    </View>
  );
}
