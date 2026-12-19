// Port of admin_web/lib/screens/onboarding_screen.dart (P1-AUTH-04, ADR-047): business name, owner name and mobile; the rest starts with defaults.
import React, { useState } from 'react';
import { KeyboardAvoidingView, ScrollView } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { ApiFailure } from '../core/api';
import { errorText } from '../core/errors';
import { indianMobile } from '../core/format';
import { api, type AppSession } from '../core/session';
import t from '../l10n/owner';
import { Btn, Card, ErrorBanner, Row, T } from '../ui/base';
import { Field, useForm } from '../ui/form';
import { C, isWeb } from '../ui/theme';

export function OnboardingScreen({ s }: { s: AppSession }) {
  const i = useSafeAreaInsets(), [error, setError] = useState<{ message: string; trace?: string | null } | null>(null);
  const f = useForm(() => ({ org: '', name: s.meta.name ?? s.meta.full_name ?? s.me?.invite?.name ?? '', phone: String(s.meta.phone ?? s.authPhone ?? '').replace(/^\+?91(?=\d{10}$)/, '') }));
  const go = async () => {
    if (!f.ok()) return;
    setError(null);
    try {
      await api.post('/onboarding', { name: f.v.name.trim(), phone: indianMobile(f.v.phone), organizationName: f.v.org.trim() });
    } catch (e) {
      if ((e as ApiFailure).code !== 'ALREADY_ONBOARDED') return setError({ message: errorText(e), trace: (e as ApiFailure).traceId });
    }
    await s.refreshAfterOnboarding();
  };
  return (
    <KeyboardAvoidingView behavior="padding" enabled={!isWeb} style={{ flex: 1, backgroundColor: C.background }}>
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ flexGrow: 1, alignItems: 'center', justifyContent: 'center', padding: 24, paddingTop: 24 + i.top, paddingBottom: 24 + i.bottom }}>
        <Card pad={24} gap={16} style={{ width: '100%', maxWidth: 560 }}>
          <T s={24} w={600} h>{t.onboardingTitle}</T><T s={13} c={C.textMuted}>{t.onboardingIntro}</T>
          <Field f={f} k="org" label={t.organizationName} placeholder={t.organizationHint} rule={(v) => !v.trim() && t.required} />
          <Field f={f} k="name" label={t.fullName} autoCapitalize="words" rule={(v) => !v.trim() && t.required} />
          <Field f={f} k="phone" label={t.mobile} placeholder={t.mobileHint} prefix="+91" inputMode="tel" rule={(v) => !indianMobile(v) && t.invalidMobile} enter={go} />
          {error && <ErrorBanner message={error.message} traceId={error.trace} />}
          <Btn label={t.finishSetup} onPress={go} />
          {/* someone who signed in earlier lands here on their next visit: show who, and a way out */}
          <Row wrap style={{ justifyContent: 'center' }}><T s={13} c={C.textMuted}>{t.signedInAs(s.email ?? s.authPhone ?? '')}</T><Btn kind="text" testID="useAnotherAccount" label={t.useAnotherAccount} onPress={s.signOut} /></Row>
        </Card>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}
