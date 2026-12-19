// Port of ops_web/lib/main.dart: the operator website for the platform's Super Admin (ADR-041).
import React, { useState } from 'react';
import type { Nav } from '../core/nav';
import { AppSession } from '../core/session';
import { OpsApp } from './app';

export default function Main({ nav }: { nav: Nav }) {
  const [s] = useState(() => new AppSession());
  return <OpsApp s={s} nav={nav} />;
}
