// Port of admin_web/lib/screens/auth_screens.dart. ADR-046: owners sign in with email + password, Google or a mobile number, tenants with name + mobile.
import * as WebBrowser from 'expo-web-browser';
import React, { useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { appLink, config } from '../core/config';
import { errorText } from '../core/errors';
import { indianMobile } from '../core/format';
import { Rules } from '../core/rules';
import { api, db, type AppSession } from '../core/session';
import { openUrl } from '../device';
import t from '../l10n/owner';
import { Art, type ArtName } from '../ui/art';
import { AuthLayout, PhoneOtp } from '../ui/auth';
import { Btn, ErrorBanner, Row, T } from '../ui/base';
import { Field, PasswordField, useForm } from '../ui/form';
import { D, GoogleLogo, Ic, LineIcon } from '../ui/icons';
import { useNav } from '../ui/routes';
import { LanguagePicker } from '../ui/language';
import { C, R } from '../ui/theme';

const back = () => appLink ?? `${window.location.origin}/`;
/** The address a sign-in or a reset link came back with: its one-time code becomes a session. */
export async function finishLogin(url: string) {
  const q = new URL(url).searchParams, code = q.get('code'), problem = q.get('error_description');
  if (problem) throw Object.assign(new Error(problem), { code: q.get('error') ?? 'oauth' });
  if (code) { const { error } = await db.auth.exchangeCodeForSession(code); if (error) throw error; }
}
/** P1-AUTH-08. A website leaves for Google and comes back; the phone app opens Google over itself. */
async function google() {
  const { data, error } = await db.auth.signInWithOAuth({ provider: 'google', options: { redirectTo: back(), skipBrowserRedirect: !!appLink } });
  if (error) throw error;
  if (!appLink) return;
  const r = await WebBrowser.openAuthSessionAsync(data.url!, appLink);
  if (r.type === 'success') await finishLogin(r.url);
}
const Page = ({ title, children }: { title: string; children: ReactNode }) => <AuthLayout tagline={t.authHeadline} body={t.authBody} title={title}><View style={{ gap: 14 }}>{children}<LanguagePicker center /></View></AuthLayout>;
/** Runs `f` and keeps its error for the page. */
function useGuard() {
  const [error, set] = useState<string | null>(null);
  return { error, run: async (f: () => Promise<unknown>) => { set(null); try { await f(); return true; } catch (e) { set(errorText(e)); return false; } } };
}
const Choice = ({ icon, label, onPress }: { icon: ReactNode; label: string; onPress: () => unknown }) => <Btn kind="outlined" onPress={onPress} style={{ minHeight: 50, borderColor: C.inputBorder }}>{icon}<T w={500} style={{ flexShrink: 1 }}>{label}</T></Btn>;
function RoleCard({ on, d, art, label, caption, onPress }: { on?: boolean; d: string; art?: ArtName; label: string; caption: string; onPress: () => void }) {
  return (
    <Pressable role={on === undefined ? 'link' : 'radio'} aria-checked={on} aria-label={label} onPress={onPress} style={({ pressed }) => ({ flexGrow: 1, flexBasis: '45%', padding: 14, borderRadius: 18, borderWidth: 1.5, borderColor: on ? C.primary : C.inputBorder, backgroundColor: on ? C.primarySoft : C.surface, opacity: pressed ? 0.85 : 1 })}>
      <View style={{ height: 76, justifyContent: 'center', marginBottom: 8 }}>{art ? <Art pic={art} size={76} /> : <View style={{ width: 44, height: 44, borderRadius: 14, alignItems: 'center', justifyContent: 'center', backgroundColor: C.chip }}><LineIcon d={d} size={22} stroke={1.8} color={C.textSecondary} /></View>}</View>
      <T w={600}>{label}</T><T s={12} c={C.textMuted}>{caption}</T>
    </Pressable>
  );
}
const otpTexts = () => ({ mobile: t.mobile, invalidMobile: t.invalidMobile, sendCode: t.sendSmsCode, codeSentTo: t.smsCodeSentTo, code: t.smsCode, verify: t.verify, useAnotherNumber: t.useAnotherNumber, resend: t.resendCode });
/** `residentSignIn`: the phone app signs the tenant in here; without it the tenant website takes over. `notice`: why the person was signed out. */
export function LoginScreen({ s, residentSignIn, notice }: { s: AppSession; residentSignIn?: (refreshToken: string) => Promise<unknown>; notice?: string | null }) {
  const [who, setWho] = useState<'owner' | 'resident' | 'caretaker'>('owner'), resident = who === 'resident', [byPhone, setByPhone] = useState(false), g = useGuard();
  return (
    <Page title={t.welcomeBack}>
      {notice && <ErrorBanner message={notice} />}
      <View role="radiogroup" style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
        <RoleCard art="owner" on={who === 'owner'} d={D.properties} label={t.roleOwner} caption={t.roleOwnerCaption} onPress={() => setWho('owner')} />
        <RoleCard art="tenant" on={resident} d={D.person} label={t.roleResident} caption={t.roleResidentCaption} onPress={() => setWho('resident')} />
        <RoleCard art="caretaker" on={who === 'caretaker'} d={D.payments} label={t.roleCaretaker} caption={t.roleCaretakerCaption} onPress={() => setWho('caretaker')} />
        {/* Not in the phone app: it has no operator pages */}
        {!residentSignIn && <RoleCard d={D.settings} label={t.roleOperator} caption={t.roleOperatorCaption} onPress={() => openUrl(config.opsSiteUrl, true)} />}
      </View>
      {who !== 'owner' ? <PasswordSignIn key={who} caretaker={!resident} onToken={resident ? residentSignIn : async (token) => { await s.setSession(token); await s.reload(); }} /> : (
        <>
          <EmailSignIn />
          {g.error && <ErrorBanner message={g.error} />}
          <Choice icon={<GoogleLogo />} label={t.continueWithGoogle} onPress={() => g.run(google)} />
          {byPhone ? (
            // ADR-031: Supabase makes and checks the code; our server delivers the SMS
            <PhoneOtp t={otpTexts()} send={async (phone) => { const { error } = await db.auth.signInWithOtp({ phone }); if (error) throw error; }} verify={async (phone, token) => { const { error } = await db.auth.verifyOtp({ phone, token, type: 'sms' }); if (error) throw error; }} />
          ) : <Choice icon={<Ic n="smartphone" size={18} />} label={t.signInWithMobile} onPress={() => setByPhone(true)} />}
        </>
      )}
    </Page>
  );
}
function EmailSignIn() {
  const f = useForm({ email: '', password: '' }), g = useGuard();
  const go = async () => { if (f.ok()) await g.run(async () => { const { error } = await db.auth.signInWithPassword({ email: f.v.email.trim(), password: f.v.password }); if (error) throw error; }); };
  return (
    <>
      <Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" autoComplete="email" rule={(v) => !Rules.email(v.trim()) && t.invalidEmail} />
      <PasswordField f={f} k="password" label={t.password} autoComplete="current-password" rule={(v) => !v && t.required} enter={go} />
      {g.error && <ErrorBanner message={g.error} />}
      <Btn testID="ownerSignIn" label={t.loginButton} onPress={go} />
    </>
  );
}
/** ADR-050: mobile number + the password the owner shared. The tenant website gets the session's token in the address fragment, which never reaches a server. */
function PasswordSignIn({ caretaker, onToken }: { caretaker: boolean; onToken?: (refreshToken: string) => Promise<unknown> }) {
  const f = useForm({ residentPhone: '', residentPassword: '' }), g = useGuard();
  const go = async () => {
    if (!f.ok()) return;
    await g.run(async () => {
      const { refreshToken } = await api.post(caretaker ? '/caretaker/login' : '/resident/login', { phone: indianMobile(f.v.residentPhone), password: f.v.residentPassword.trim() });
      await (onToken ? onToken(refreshToken) : openUrl(`${config.residentAppUrl}/#rt=${encodeURIComponent(refreshToken)}`, true));
    });
  };
  return (
    <>
      <View style={{ paddingHorizontal: 14, paddingVertical: 12, borderRadius: R.md, backgroundColor: C.surfaceAlt }}><T s={13} c={C.textLabel}>{caretaker ? t.caretakerSignInHint : t.residentSignInHint}</T></View>
      <Field f={f} k="residentPhone" label={t.loginId} prefix="+91" placeholder="9876543210" inputMode="tel" autoComplete="tel" rule={(v) => !indianMobile(v) && t.invalidMobile} />
      <PasswordField f={f} k="residentPassword" label={t.password} autoComplete="current-password" rule={(v) => !v.trim() && t.required} enter={go} />
      {g.error && <ErrorBanner message={g.error} />}
      <Btn testID={caretaker ? 'caretakerSignIn' : 'residentSignIn'} label={caretaker ? t.loginAsCaretaker : t.loginAsResident} onPress={go} />
    </>
  );
}
/** Not linked from the login page (ADR-046): the way in for an owner with neither Google nor a linked mobile number. */
export function ForgotPasswordScreen() {
  const f = useForm({ email: '' }), g = useGuard(), nav = useNav(), [sent, setSent] = useState(false);
  const go = async () => { if (f.ok()) setSent(await g.run(async () => { const { error } = await db.auth.resetPasswordForEmail(f.v.email.trim(), { redirectTo: back() }); if (error) throw error; })); };
  return (
    <Page title={t.resetTitle}>
      {sent ? <T>{t.resetSent}</T> : <><T>{t.resetBody}</T><Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" autoComplete="email" rule={(v) => !Rules.email(v) && t.invalidEmail} enter={go} />{g.error && <ErrorBanner message={g.error} />}<Btn label={t.sendLink} onPress={go} /></>}
      <Btn kind="text" label={t.backToLogin} onPress={() => nav.go('/login')} />
    </Page>
  );
}
/** Opened from the link in the reset e-mail. */
export function NewPasswordScreen({ s }: { s: AppSession }) {
  const f = useForm({ password: '' }), g = useGuard(), go = async () => { if (f.ok()) await g.run(() => s.setNewPassword(f.v.password)); };
  return <Page title={t.newPasswordTitle}><PasswordField f={f} k="password" label={t.newPassword} help={t.passwordRule} autoComplete="new-password" rule={(v) => !Rules.password(v) && t.passwordRule} enter={go} />{g.error && <ErrorBanner message={g.error} />}<Btn label={t.savePassword} onPress={go} /></Page>;
}

