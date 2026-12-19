// Port of mobile_app/lib/rooms_one_app.dart (MOB-01, ADR-045): one Android app. Signed out = the shared login; after that the role decides.
import React, { useEffect, useRef, useState } from 'react';
import { View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import type { Nav } from '../core/nav';
import { prefs } from '../core/prefs';
import { AppSession } from '../core/session';
import { use } from '../core/store';
import { OwnerApp } from '../owner/app';
import { TenantApp } from '../tenant/app';
import { TenantSession } from '../tenant/session';
import { lang } from '../tenant/ui';
import { EmptyState } from '../ui/base';
import { C } from '../ui/theme';

const KEY = 'residentLogin';
export function RoomsOneApp({ s, nav, residentLogin }: { s: AppSession; nav: Nav; residentLogin: boolean }) {
  use(s);
  // Signed in with the Resident form. A new resident has no role until their invite is joined; without this they would land on the
  // owner's set-up page. Saved, because the app can be closed in between.
  const login = useRef(residentLogin), tenant = useRef<TenantSession | null>(null), notice = useRef<string | null>(null);
  const setLogin = (v: boolean) => { if (login.current !== v) { login.current = v; void prefs.set(KEY, v ? '1' : null); } };
  const role = s.me?.role, isTenant = s.status !== 'signedOut' && (role === 'RESIDENT' || (!role && login.current));
  if (isTenant) { tenant.current ??= new TenantSession(s); notice.current = null; } else if (tenant.current) {
    if (tenant.current.accessEnded) notice.current = lang.t.accessEnded; // ADR-039: why a tenant who moved out is back on the login page
    tenant.current.dispose(); tenant.current = null; setLogin(false);
  }
  useEffect(() => () => tenant.current?.dispose(), []);
  const residentSignIn = async (refreshToken: string) => {
    setLogin(true);
    try { await s.setSession(refreshToken); await s.reload(); } catch (e) { setLogin(false); throw e; } // the button stays busy until the tenant's app is there
  };
  if (tenant.current) return <View testID="tenantApp" style={{ flex: 1 }}><TenantApp s={tenant.current} nav={nav} /></View>;
  if (s.status !== 'signedOut' && role === 'SUPER_ADMIN') {
    return <SafeAreaView style={{ flex: 1, justifyContent: 'center', backgroundColor: C.surface }}><EmptyState icon="computer_outlined" message="This is an operator account. Please use the operator website." action="Sign out" onAction={s.signOut} /></SafeAreaView>;
  }
  return <View testID="ownerApp" style={{ flex: 1 }}><OwnerApp s={s} nav={nav} residentSignIn={residentSignIn} notice={notice.current} /></View>;
}
export default function Main({ nav }: { nav: Nav }) {
  const [start, setStart] = useState<{ s: AppSession; resident: boolean } | null>(null);
  useEffect(() => { void (async () => { await lang.init(); const resident = (await prefs.get(KEY)) === '1'; setStart({ s: new AppSession(), resident }); })(); }, []);
  return start && <RoomsOneApp s={start.s} nav={nav} residentLogin={start.resident} />;
}
