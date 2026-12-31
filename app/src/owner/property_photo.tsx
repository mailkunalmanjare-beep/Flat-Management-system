// P1-PROP-01: the photo of a property, on its card and on its page.
import React, { useEffect, useState } from 'react';
import { Image, View, type StyleProp, type ViewStyle } from 'react-native';
import { api } from '../core/session';
import { pickPhoto } from '../device';
import { Art } from '../ui/art';
import { Ic } from '../ui/icons';
import { C } from '../ui/theme';
import { t, upload } from './ui';

/** Signed links last 15 minutes. Using one again keeps the picture in the browser's cache, so it does not blink on every visit. */
const links = new Map<string, { url: string; until: number }>();
const saved = (key?: string | null) => { const l = key ? links.get(key) : undefined; return l && l.until > Date.now() ? l.url : null; };
async function linkOf(key: string): Promise<string> {
  const url = saved(key) ?? ((await api.get('/files/download-url', { key })).url as string);
  if (!saved(key)) links.set(key, { url, until: Date.now() + 12 * 60000 });
  return url;
}
/** The picture is already on this device: no download needed to show it. */
export const remember = (key: string, uri: string) => links.set(key, { url: uri, until: Infinity });
/** Lets the owner choose a picture and stores it: its key, or null when the chooser was closed. PNG stays PNG. */
export async function pickPropertyPhoto(): Promise<string | null> {
  const p = await pickPhoto(false, true);
  if (!p) return null;
  const key = await upload('properties', p);
  if (p.uri) remember(key, p.uri);
  return key;
}
/** The picture, or a soft blue area with a building when there is none (or it cannot be loaded). */
export function PropertyPhoto({ photo, name, height, style, icon = 'apartment_outlined', testID = 'propertyPhoto' }: { photo?: string | null; name: string; height: number; icon?: string; testID?: string; style?: StyleProp<ViewStyle> }) {
  const [url, setUrl] = useState(saved(photo)), [bad, setBad] = useState(false);
  useEffect(() => {
    let here = true;
    setUrl(saved(photo)); setBad(false);
    if (photo) linkOf(photo).then((u) => here && setUrl(u), () => here && setBad(true));
    return () => { here = false; };
  }, [photo]);
  return (
    <View style={[{ height, backgroundColor: C.primarySoft, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }, style]}>
      {photo && url && !bad ? <Image testID={testID} source={{ uri: url }} onError={() => setBad(true)} resizeMode="cover" accessibilityLabel={t.photoOf(name)} style={{ width: '100%', height: '100%' }} />
        : (!photo || bad) && (icon === 'apartment_outlined' ? <Art pic="building" size={height - 60} style={{ marginBottom: 40 }} /> : <Ic n={icon} size={64} color={C.primaryMuted} />)}
    </View>
  );
}
