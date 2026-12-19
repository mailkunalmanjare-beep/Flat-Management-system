// Draws the open pages of one app (go_router's part): a page under another one stays as it was.
import React, { createContext, useContext, useEffect, type ReactNode } from 'react';
import { BackHandler, Platform, View } from 'react-native';
import { matchRoute, type Nav, type Query } from '../core/nav';
import { use } from '../core/store';
import { closeAllLayers } from './overlay';

export type Page = { path: string; first: boolean; top: boolean; id: string; query: Query };
const PageCtx = createContext<Page>({ path: '/', first: true, top: true, id: '', query: {} });
export const NavCtx = createContext<Nav>(null as any);
export const usePage = () => useContext(PageCtx);
export const useNav = () => useContext(NavCtx);

type Props = { nav: Nav; table: Record<string, () => ReactNode>; redirect: (path: string) => string | null; loading: ReactNode };
/** `redirect` says where this user must be instead. While loading the address stays, so a refresh keeps the page. */
export function Routes({ nav, table, redirect, loading }: Props) {
  use(nav);
  const gate = redirect(nav.path), m = matchRoute(table, nav.full), to = gate && gate !== '/loading' ? gate : !gate && !m ? '/' : null;
  useEffect(() => { if (gate) closeAllLayers(); }, [gate]);
  useEffect(() => { if (to) nav.replace(to); }, [to, nav, nav.full]);
  useEffect(() => {
    if (Platform.OS === 'web') { window.addEventListener?.('popstate', closeAllLayers); return () => window.removeEventListener?.('popstate', closeAllLayers); }
    const s = BackHandler.addEventListener('hardwareBackPress', nav.back);
    return () => s.remove();
  }, [nav]);
  if (gate === '/loading') return <>{loading}</>;
  if (to) return null;
  return (
    <NavCtx.Provider value={nav}>
      {nav.stack.map((e, i) => {
        const r = matchRoute(table, e.path), top = i === nav.stack.length - 1;
        return r && <View key={e.n} style={{ flex: 1, display: top ? 'flex' : 'none' }}><PageCtx.Provider value={{ path: e.path.split('?')[0], first: i === 0, top, id: r.id, query: r.query }}>{r.value()}</PageCtx.Provider></View>;
      })}
    </NavCtx.Provider>
  );
}
