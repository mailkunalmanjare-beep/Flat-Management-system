// Ports of ui_kit/lib/src/{auth_layout,phone_otp}.dart and LoadingScreen.
import React, { useState, type ReactNode } from 'react';
import { KeyboardAvoidingView, ScrollView, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { uiWords } from '../core/lang';
import { errorText } from '../core/errors';
import { indianMobile } from '../core/format';
import { Btn, ErrorBanner, Row, Spinner, T } from './base';
import { Field, useForm } from './form';
import { D, LineIcon } from './icons';
import { C, isWeb, productName, R, usePhone } from './theme';

/** Sign-in pages: form on white; on wide screens a blue panel with the headline beside it. */
export function AuthLayout({ tagline, body, title, subtitle, footer, children, width = 400 }: { tagline: string; body?: string; title?: string; subtitle?: string; footer?: ReactNode; children: ReactNode; width?: number }) {
  const phone = usePhone(), win = useWindowDimensions(), i = useSafeAreaInsets();
  const form = (
    <KeyboardAvoidingView behavior="padding" enabled={!isWeb} style={{ flex: 1, backgroundColor: C.surface, borderRadius: phone ? 0 : 26 }}>
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ flexGrow: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: phone ? 20 : 40, paddingVertical: phone ? 24 : 40 }}>
        <View style={{ width: '100%', maxWidth: width }}>
          {title && <T s={28} w={600} lh={1.3} h>{title}</T>}{subtitle && <T c={C.textMuted} style={{ marginTop: 4 }}>{subtitle}</T>}{(title || subtitle) && <View style={{ height: 16 }} />}
          {children}
          {footer && <View style={{ marginTop: 16, paddingTop: 14, borderTopWidth: 1, borderColor: C.divider }}>{footer}</View>}
        </View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
  if (phone) return <View style={{ flex: 1, backgroundColor: C.surface, paddingTop: i.top, paddingBottom: i.bottom }}>{form}</View>;
  return (
    <View style={{ flex: 1, backgroundColor: C.background, padding: 24, alignItems: 'center' }}>
      <View style={{ flex: 1, width: '100%', maxWidth: 1400, flexDirection: 'row', gap: 16, padding: 16, backgroundColor: C.frame, borderRadius: R.frame }}>{win.width >= 900 && <BrandPanel headline={tagline} body={body} />}{form}</View>
    </View>
  );
}
function BrandPanel({ headline, body }: { headline: string; body?: string }) {
  return (
    <View style={{ flex: 1, padding: 40, borderRadius: 26, overflow: 'hidden', backgroundColor: C.primary }}>
      <View style={{ position: 'absolute', right: -120, bottom: -140, width: 460, height: 460, borderRadius: 230, borderWidth: 60, borderColor: '#4D8DF5' }} />
      <Row gap={12}><View style={{ width: 42, height: 42, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: '#fff' }}><LineIcon d={D.house} size={24} color={C.primary} stroke={1.8} /></View><T s={22} w={600} c="#fff">{productName}</T></Row>
      <View style={{ flex: 1 }} />
      <T s={44} w={600} lh={1.15} ls={-1} c="#fff" style={{ maxWidth: 460 }}>{headline}</T>{body && <T s={15} c={C.primaryTint} style={{ maxWidth: 420, marginTop: 18 }}>{body}</T>}
      <View aria-hidden style={{ marginTop: 18, maxWidth: 340, paddingHorizontal: 20, paddingVertical: 18, borderRadius: R.lg, backgroundColor: '#fff', boxShadow: '0 18px 40px rgba(20,30,50,0.25)' }}>
        <Row><T s={12} c={C.textMuted} style={{ flex: 1 }}>{uiWords.collected}</T><View style={{ paddingHorizontal: 10, paddingVertical: 3, borderRadius: 99, backgroundColor: C.successSoft }}><T s={11} w={500} c={C.success}>↑ 3.2%</T></View></Row>
        <T s={28} w={600} style={{ marginVertical: 8 }}>₹2,75,550</T>
        <View style={{ flexDirection: 'row', gap: 6, height: 44, alignItems: 'flex-end' }}>{[0.5, 0.65, 0.55, 0.8, 1].map((h, i) => <View key={i} style={{ flex: 1, height: 44 * h, borderRadius: 99, backgroundColor: i === 4 ? C.primary : C.primaryMuted }} />)}</View>
      </View>
    </View>
  );
}
/** While the session loads; the message and Retry when the server cannot be reached. */
export function LoadingScreen({ error, onRetry, onSignOut }: { error: string | null; onRetry: () => unknown; onSignOut: () => unknown }) {
  return (
    <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24, backgroundColor: C.background }}>
      {error ? <View style={{ width: '100%', maxWidth: 440, gap: 12 }}><ErrorBanner message={error} /><Btn label={uiWords.retry} onPress={onRetry} /><Btn kind="text" label={uiWords.signOut} onPress={onSignOut} /></View> : <Spinner />}
    </View>
  );
}

export type OtpTexts = { mobile: string; invalidMobile: string; sendCode: string; codeSentTo: (phone: string) => string; code: string; verify: string; useAnotherNumber: string; resend: string };
/** Phone sign-in (ADR-031): Supabase makes and checks the code; our server delivers the SMS. */
export function PhoneOtp({ t, send, verify }: { t: OtpTexts; send: (phone: string) => Promise<unknown>; verify: (phone: string, code: string) => Promise<unknown> }) {
  const f = useForm({ otpPhone: '', otpCode: '' }), [to, setTo] = useState<string | null>(null), [error, setError] = useState<string | null>(null), [busy, setBusy] = useState(false);
  const run = async (g: () => Promise<unknown>) => { setBusy(true); setError(null); try { await g(); } catch (e) { setError(errorText(e)); } setBusy(false); };
  const sendTo = (p: string) => run(async () => { await send(p); setTo(p); f.set({ otpCode: '' }); });
  const first = () => { if (!busy && f.ok()) return sendTo(indianMobile(f.v.otpPhone)!); };
  const check = () => { if (!busy && f.ok()) return run(() => verify(to!, f.v.otpCode.trim())); };
  return (
    <View style={{ gap: 14 }}>
      {error && <ErrorBanner message={error} />}
      {to === null ? <>
        <Field key="p" f={f} k="otpPhone" label={t.mobile} prefix="+91" inputMode="tel" autoComplete="tel" rule={(v) => !indianMobile(v) && t.invalidMobile} enter={first} />
        <Btn label={t.sendCode} busy={busy} onPress={first} testID="sendCode" />
      </> : <>
        <T>{t.codeSentTo(to)}</T>
        <Field key="c" f={f} k="otpCode" label={t.code} inputMode="numeric" autoComplete="one-time-code" maxLength={6} rule={(v) => !/^\d{6}$/.test(v.trim()) && t.code} enter={check} />
        <Btn label={t.verify} busy={busy} onPress={check} testID="verifyCode" />
        <Row wrap style={{ justifyContent: 'center' }}><Btn kind="text" label={t.resend} disabled={busy} onPress={() => sendTo(to)} /><T c={C.textMuted}>·</T><Btn kind="text" label={t.useAnotherNumber} disabled={busy} onPress={() => { setTo(null); setError(null); f.set({ otpCode: '' }); }} /></Row>
      </>}
    </View>
  );
}
