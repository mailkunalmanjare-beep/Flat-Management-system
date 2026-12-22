// Voice (P1-VOICE-01): speak instead of typing, record a voice note, play one. Words come from the app that uses them.
import React, { useEffect, useRef, useState } from 'react';
import { Platform } from 'react-native';
import { openUrl, startRecording, type Picked, type Recorder } from '../device';
import { Btn, Row } from './base';
import { act } from './overlay';

export type VoiceWords = { speak: string; stop: (time: string) => string; writing: string; record: string; remove: string; play: string };
const MAX = 120; // seconds: a voice note or a spoken message of two minutes at most
const clock = (s: number) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;

let active: (() => Promise<unknown>) | null = null; // one recording at a time: starting another ends this one
/** Records while `on`; stops by itself after two minutes. */
function useRecording(done: (p: Picked) => Promise<void>) {
  const rec = useRef<Recorder | null>(null), [on, setOn] = useState(false), [secs, setSecs] = useState(0);
  useEffect(() => () => { if (rec.current) { rec.current.cancel(); active = null; } }, []);
  useEffect(() => {
    if (!on) return;
    const i = setInterval(() => setSecs((s) => s + 1), 1000);
    return () => clearInterval(i);
  }, [on]);
  const toggle = () => act(async () => {
    if (!rec.current) { await active?.(); rec.current = await startRecording(); active = toggle; setSecs(0); setOn(true); return; }
    const r = rec.current; rec.current = null; active = null; setOn(false);
    await done(await r.stop());
  });
  useEffect(() => { if (on && secs >= MAX) void toggle(); }, [secs]); // eslint-disable-line react-hooks/exhaustive-deps
  return { on, secs, toggle };
}

/** 🎤 next to a text box: tap, speak, tap again; the words are added to the box, to be checked before saving. */
export function SpeakButton({ toText, onText, words, testID = 'speak' }: { toText: (p: Picked) => Promise<string>; onText: (text: string) => void; words: VoiceWords; testID?: string }) {
  const [busy, setBusy] = useState(false);
  const r = useRecording(async (p) => { setBusy(true); try { onText(await toText(p)); } finally { setBusy(false); } });
  return <Btn testID={testID} small kind={r.on ? 'filled' : 'outlined'} danger={r.on} icon={r.on ? 'stop' : 'mic'} disabled={busy} label={busy ? words.writing : r.on ? words.stop(clock(r.secs)) : words.speak} onPress={r.toggle} style={{ alignSelf: 'flex-start' }} />;
}
/** Adds a spoken text to what is already typed. */
export const addText = (now: string, spoken: string) => (now.trim() ? `${now.trimEnd()} ${spoken}` : spoken);

/** A voice note that is sent as sound: record, listen, record again or remove. */
export function VoiceNote({ value, onChange, words, testID = 'voiceNote' }: { value: Picked | null; onChange: (p: Picked | null) => void; words: VoiceWords; testID?: string }) {
  const r = useRecording(async (p) => onChange(p));
  if (value && !r.on) return <Row wrap gap={8}><Player uri={value.uri ?? ''} /><Btn testID={testID + 'Remove'} small kind="text" icon="delete_outline" label={words.remove} onPress={() => onChange(null)} /></Row>;
  return <Btn testID={testID} small kind={r.on ? 'filled' : 'outlined'} danger={r.on} icon={r.on ? 'stop' : 'keyboard_voice'} label={r.on ? words.stop(clock(r.secs)) : words.record} onPress={r.toggle} style={{ alignSelf: 'flex-start' }} />;
}
/** A stored voice note: the private link is asked for only when someone taps play. */
export function StoredVoice({ link, words, testID = 'playVoice' }: { link: () => Promise<string>; words: VoiceWords; testID?: string }) {
  const [uri, setUri] = useState<string | null>(null);
  if (uri) return <Player uri={uri} auto />;
  return <Btn testID={testID} small kind="outlined" icon="play_arrow" label={words.play} onPress={() => act(async () => { const u = await link(); if (Platform.OS === 'web') setUri(u); else await openUrl(u); })} style={{ alignSelf: 'flex-start' }} />;
}
function Player({ uri, auto }: { uri: string; auto?: boolean }) {
  if (Platform.OS !== 'web') return null;
  return React.createElement('audio', { src: uri, controls: true, autoPlay: auto, 'data-testid': 'player', style: { width: 300, maxWidth: '100%', height: 40 } });
}
