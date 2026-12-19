// Ports of ops_web/lib/{main,router}.dart and auth_screens.dart (ADR-041): the operator's pages and who may see them.
import React, { useEffect, useState } from 'react';
import { View } from 'react-native';
import { config } from '../core/config';
import { errorText } from '../core/errors';
import type { Nav } from '../core/nav';
import { opsRedirect, opsStatus } from '../core/redirects';
import { db, type AppSession } from '../core/session';
import { use } from '../core/store';
import { AuthLayout, LoadingScreen } from '../ui/auth';
import { Btn, ErrorBanner, T } from '../ui/base';
import { PasswordField, useForm } from '../ui/form';
import { Routes } from '../ui/routes';
import { AnnouncementsScreen, DashboardScreen, JobsScreen, OrganizationScreen, OrganizationsScreen, OwnerInvitesScreen, PlansScreen, UsersScreen } from './platform';
import { AgreementDetailScreen, AgreementListScreen, PoliceDetailScreen, PoliceListScreen } from './requests';
import { OpsCtx, required, t, useOps } from './ui';

const pages = {
  '/': () => <DashboardScreen />, '/organizations': () => <OrganizationsScreen />, '/organizations/:id': () => <OrganizationScreen />, '/owner-invites': () => <OwnerInvitesScreen />, '/agreements': () => <AgreementListScreen />, '/agreements/:id': () => <AgreementDetailScreen />,
  '/police': () => <PoliceListScreen />, '/police/:id': () => <PoliceDetailScreen />, '/users': () => <UsersScreen />, '/announcements': () => <AnnouncementsScreen />, '/plans': () => <PlansScreen />, '/jobs': () => <JobsScreen />, '/login': () => <LoginScreen />, '/not-operator': () => <NotOperatorScreen />,
};
export function OpsApp({ s, nav }: { s: AppSession; nav: Nav }) {
  use(s);
  useEffect(() => { if (typeof document !== 'undefined') document.title = t.appName; }, []);
  return <OpsCtx.Provider value={s}><Routes nav={nav} table={pages} redirect={(p) => opsRedirect(opsStatus(s.status, s.me?.role), p)} loading={<LoadingScreen error={s.error} onRetry={s.reload} onSignOut={s.signOut} />} /></OpsCtx.Provider>;
}
/** Password only: there is one operator login (no sign-up, no Google). */
function LoginScreen() {
  const f = useForm({ password: '' }), [error, setError] = useState<string | null>(null);
  const go = async () => {
    if (!f.ok()) return;
    setError(null);
    try { const r = await db.auth.signInWithPassword({ email: config.operatorLogin, password: f.v.password }); if (r.error) throw r.error; } catch (e) { setError(errorText(e)); }
  };
  return (
    <AuthLayout tagline={t.tagline} title={t.signInTitle}>
      <View style={{ gap: 16 }}>
        {error && <ErrorBanner message={error} />}
        <PasswordField f={f} k="password" label={t.password} autoComplete="current-password" rule={required} enter={go} /><Btn testID="signIn" label={t.signInTitle} onPress={go} />
      </View>
    </AuthLayout>
  );
}
/** An owner or resident opened the operator site. */
function NotOperatorScreen() {
  const { s } = useOps();
  return <AuthLayout tagline={t.tagline} title={t.notOperatorTitle}><View style={{ gap: 20 }}><T>{t.notOperatorBody}</T><Btn label={t.signOut} onPress={s.signOut} /></View></AuthLayout>;
}
