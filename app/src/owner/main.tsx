// Port of admin_web/lib/main.dart: the owner website. Supabase itself reads the one-time code a sign-in or reset link comes back with.
import React, { useEffect, useState } from 'react';
import { lang } from '../core/lang';
import type { Nav } from '../core/nav';
import { AppSession } from '../core/session';
import { OwnerApp } from './app';

export default function Main({ nav }: { nav: Nav }) {
  const [s, setS] = useState<AppSession | null>(null);
  useEffect(() => { void lang.init().then(() => setS(new AppSession())); }, []);
  return s && <OwnerApp s={s} nav={nav} />;
}
