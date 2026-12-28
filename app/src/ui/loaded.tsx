// Port of Loaded / Reload in resident_app/lib/screens/widgets.dart, used by all three apps.
import React, { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';
import { View } from 'react-native';
import { uiWords } from '../core/lang';
import { pageCache } from '../core/cache';
import { errorText } from '../core/errors';
import { Btn, ErrorBanner, Spinner } from './base';
import { act, toast } from './overlay';
import { usePage } from './routes';
import { Reload } from './shell';

export type Loading<D> = { data: D | undefined; error: string | null; reload: () => Promise<void>; set: (d: D) => void };

/** Loads when `key` changes; `keep` shows the last copy first. A new `tick`, or coming back to the page, refreshes quietly.
    `reload` throws when it fails, and what is on the page stays. */
export function useLoad<D>(load: () => Promise<D>, key = '', { keep = false, tick = 0 as unknown } = {}): Loading<D> {
  const last = () => (keep ? (pageCache.get(key) as D | undefined) : undefined);
  const [s, setS] = useState<{ key: string; data?: D; error: string | null }>(() => ({ key, data: last(), error: null }));
  const run = useRef(0), fn = useRef(load), seen = useRef(''), { top } = usePage();
  fn.current = load;
  const start = useCallback(async () => {
    const id = ++run.current, data = await fn.current();
    if (id !== run.current) return;
    if (keep) pageCache.set(key, data);
    setS({ key, data, error: null });
  }, [key, keep]);
  const now = `${key}|${tick}`;
  useEffect(() => {
    if (!top) { seen.current = ''; return; }
    if (seen.current === now) return;
    const first = !seen.current.startsWith(key + '|');
    seen.current = now;
    if (first) setS((o) => (o.key === key && o.data !== undefined ? o : { key, data: last(), error: null }));
    const p = start(), id = run.current;
    p.catch((e) => {
      if (id !== run.current) return;
      if (last() !== undefined) toast(errorText(e)); // an old copy stays on the page: say so
      setS((o) => (o.key === key && o.data !== undefined ? o : { key, error: errorText(e) }));
    });
  }, [now, top, start]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => () => { run.current++; seen.current = ''; }, []);
  const cur = s.key === key ? s : { data: last(), error: null };
  return { data: cur.data, error: cur.error, reload: start, set: (data) => setS({ key, data, error: null }) };
}
/** Spinner, error with Retry, or the content (pull to refresh around it). `frame` draws the page around the first two. */
export function Loaded<D>({ of, children, retry = uiWords.retry, frame = (x) => x }: { of: Loading<D>; children: (d: D, reload: () => Promise<void>) => ReactNode; retry?: string; frame?: (x: ReactNode) => ReactNode }) {
  const { reload } = of, pull = useCallback(async () => void (await act(reload)), [reload]);
  if (of.data !== undefined) return <Reload.Provider value={pull}>{children(of.data, reload)}</Reload.Provider>;
  return <>{frame(of.error ? <View style={{ padding: 24, alignItems: 'center', gap: 8 }}><ErrorBanner message={of.error} /><Btn kind="text" label={retry} onPress={reload} /></View> : <Spinner />)}</>;
}
