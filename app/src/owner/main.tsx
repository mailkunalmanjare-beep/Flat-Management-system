// Port of admin_web/lib/main.dart: the owner website. Supabase itself reads the one-time code a sign-in or reset link comes back with.
import React, { useState } from 'react';
import type { Nav } from '../core/nav';
import { AppSession } from '../core/session';
import { OwnerApp } from './app';

export default function Main({ nav }: { nav: Nav }) {
  const [s] = useState(() => new AppSession());
  return <OwnerApp s={s} nav={nav} />;
}
