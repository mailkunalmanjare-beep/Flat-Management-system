// Ports of resident_app/lib/{app,router}.dart and login_screen.dart: the tenant app's pages and who may see them.
import React, { useEffect } from 'react';
import { View } from 'react-native';
import { errorText } from '../core/errors';
import { indianMobile } from '../core/format';
import type { Nav } from '../core/nav';
import { tenantRedirect } from '../core/redirects';
import { use } from '../core/store';
import { AuthLayout, LoadingScreen } from '../ui/auth';
import { Btn, ErrorBanner, T } from '../ui/base';
import { Field, PasswordField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { Routes } from '../ui/routes';
import { C, isWeb, productName } from '../ui/theme';
import { AgreementScreen } from './agreement';
import { BillScreen, BillsScreen, PaymentsScreen } from './bills';
import { ComplaintScreen, ComplaintsScreen, NewComplaintScreen } from './complaints';
import { HomeScreen } from './home';
import { DocumentsScreen, FamilyScreen, LeaseScreen, MoreScreen } from './more';
import { NoticesScreen, NotificationsScreen } from './notices';
import { PayScreen, ReceiptScreen } from './pay_screens';
import { PoliceScreen } from './police';
import { ProfileScreen } from './profile';
import type { TenantSession } from './session';
import { parentOf, TenantCtx, useT, useTenant } from './ui';

const pages = {
  '/': () => <HomeScreen />, '/bills': () => <BillsScreen />, '/bills/:id': () => <BillScreen />, '/payments': () => <PaymentsScreen />, '/payments/:id': () => <ReceiptScreen />, '/pay': () => <PayScreen />,
  '/complaints': () => <ComplaintsScreen />, '/complaints/new': () => <NewComplaintScreen />, '/complaints/:id': () => <ComplaintScreen />, '/notices': () => <NoticesScreen />, '/notifications': () => <NotificationsScreen />,
  '/more': () => <MoreScreen />, '/more/family': () => <FamilyScreen />, '/more/lease': () => <LeaseScreen />, '/more/documents': () => <DocumentsScreen />, '/more/profile': () => <ProfileScreen />, '/more/police': () => <PoliceScreen />, '/more/agreement': () => <AgreementScreen />,
  '/login': () => <LoginScreen />, '/no-access': () => <NoAccessScreen />,
};
export function TenantApp({ s, nav }: { s: TenantSession; nav: Nav }) {
  use(s);
  nav.parentOf = parentOf;
  const brand = s.me?.organization?.brand ?? productName;
  useEffect(() => { if (isWeb && typeof document !== 'undefined') document.title = brand; }, [brand]);
  return <TenantCtx.Provider value={s}><Routes nav={nav} table={pages} redirect={(p) => tenantRedirect(s.status, p)} loading={<LoadingScreen error={s.app.error} onRetry={s.app.reload} onSignOut={s.signOut} />} /></TenantCtx.Provider>;
}

/** P2-RES-02 sign-in (ADR-050): mobile number + the password the owner shared; the server answers with a session. */
function LoginScreen() {
  const { s, t } = useTenant(), f = useForm({ loginPhone: '', loginPassword: '' }), [error, setError] = React.useState<string | null>(null);
  const go = async () => {
    if (!f.ok()) return;
    setError(null);
    try {
      const r = await s.api.post('/resident/login', { phone: indianMobile(f.v.loginPhone), password: f.v.loginPassword.trim() });
      await s.app.setSession(r.refreshToken);
    } catch (e) { setError(errorText(e)); }
  };
  return (
    <AuthLayout art="tenant" tagline={t.tagline} title={t.signInTitle} subtitle={t.signInHint}>
      <View style={{ gap: 16 }}>
        {error ? <ErrorBanner message={error} /> : s.accessEnded && <ErrorBanner testID="accessEnded" message={t.accessEnded} />}
        <Field f={f} k="loginPhone" label={t.loginId} prefix="+91" inputMode="tel" autoComplete="tel" rule={(v) => !indianMobile(v) && t.invalidMobile} />
        <PasswordField f={f} k="loginPassword" label={t.password} autoComplete="current-password" rule={(v) => !v.trim() && t.required} enter={go} />
        <Btn testID="loginButton" label={t.signInTitle} onPress={go} />
      </View>
    </AuthLayout>
  );
}
/** No invite / owner account / load error ("Ask your owner for an invite"). */
function NoAccessScreen() {
  const { s } = useTenant(), t = useT();
  const [title, body] = s.status === 'notResident' ? [t.notResidentTitle, t.notResidentBody] : s.status === 'error' ? [t.genericError, s.error ?? ''] : [t.noInviteTitle, t.noInviteBody(s.signedInAs)];
  return (
    <AuthLayout tagline={t.tagline}>
      <View style={{ gap: 12 }}>
        <View style={{ alignItems: 'center' }}><Ic n="mark_email_unread_outlined" size={48} color={C.primary} /></View>
        <T s={24} w={600} center h>{title}</T><T center c={C.textMuted}>{body}</T>
        <Btn label={t.tryAgain} onPress={s.retry} /><Btn kind="text" label={t.signOut} onPress={s.signOut} />
      </View>
    </AuthLayout>
  );
}
