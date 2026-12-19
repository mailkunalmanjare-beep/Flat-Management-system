// Port of resident_app/lib/main.dart: the tenant website.
import React, { useEffect, useState } from 'react';
import type { Nav } from '../core/nav';
import { AppSession, db } from '../core/session';
import { TenantApp } from './app';
import { TenantSession } from './session';
import { lang } from './ui';

/** ADR-033: signed in on the owner website's Resident choice → "#rt=<refresh token>". It leaves the address bar first and is used once; a bad one just leaves the login page. */
export async function takeToken(win: Window, use: (token: string) => Promise<unknown>) {
  const h = win.location.hash;
  if (!h.startsWith('#rt=')) return;
  win.history.replaceState(null, '', win.location.pathname);
  try { await use(decodeURIComponent(h.slice(4))); } catch { /* the login page */ }
}
export default function Main({ nav }: { nav: Nav }) {
  const [s, setS] = useState<TenantSession | null>(null);
  useEffect(() => { void (async () => { await lang.init(); await takeToken(window, (t) => db.auth.refreshSession({ refresh_token: t })); setS(new TenantSession(new AppSession())); })(); }, []);
  return s && <TenantApp s={s} nav={nav} />;
}
