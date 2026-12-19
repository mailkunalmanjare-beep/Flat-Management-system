// Port of admin_web/lib/screens/security_screens.dart (P1-AUTH-06): the 6-digit code at sign-in, and setting up or removing the authenticator.
import React, { useState } from 'react';
import { errorText } from '../core/errors';
import { fmtDateTime } from '../core/format';
import { db, type AppSession } from '../core/session';
import t from '../l10n/owner';
import { AuthLayout } from '../ui/auth';
import { Btn, Card, Chip, Col, ErrorBanner, H2, IconTile, T, Tile } from '../ui/base';
import { Field, useForm } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { Dialog, openDialog } from '../ui/overlay';
import { C, productName } from '../ui/theme';
import { ask, Frame, Load, Page, useOwner } from './ui';

const code = (v: string) => !/^\d{6}$/.test(v.trim()) && t.codeRule;
const mfa = () => db.auth.mfa;
async function factors() { const { data, error } = await mfa().listFactors(); if (error) throw error; return data.totp; }
async function verify(factorId: string, v: string) { const { error } = await mfa().challengeAndVerify({ factorId, code: v.trim() }); if (error) throw error; }

export function MfaScreen({ s }: { s: AppSession }) {
  const f = useForm({ code: '' }), [error, setError] = useState<string | null>(null);
  const go = async () => {
    if (!f.ok()) return;
    setError(null);
    try { await verify((await factors())[0].id, f.v.code); await s.reload(); } catch (e) { setError(errorText(e)); }
  };
  return (
    <AuthLayout tagline={t.tagline} title={t.mfaTitle} subtitle={t.mfaBody}>
      <Col gap={14}><Field f={f} k="code" label={t.mfaCode} inputMode="numeric" autoComplete="one-time-code" maxLength={6} autoFocus rule={code} enter={go} />{error && <ErrorBanner message={error} />}<Btn label={t.verify} onPress={go} /><Btn kind="text" label={t.signOut} onPress={s.signOut} /></Col>
    </AuthLayout>
  );
}
function Setup({ id, secret, uri, close }: { id: string; secret: string; uri: string; close: (v?: boolean) => void }) {
  const f = useForm({ code: '' }), [error, setError] = useState<string | null>(null);
  const go = async () => { if (!f.ok()) return; try { await verify(id, f.v.code); close(true); } catch (e) { setError(errorText(e)); } };
  return (
    <Dialog title={t.mfaSetupTitle} width={440} close={() => close()} actions={[{ label: t.cancel, kind: 'text', onPress: () => close() }, { label: t.verify, onPress: go }]}>
      <Col gap={10}><T>{t.mfaSetupBody}</T><T s={13} c={C.textMuted}>{t.mfaSecret}</T><T s={16} w={600} sel>{secret}</T><T s={13} c={C.textMuted}>{t.mfaUri}</T><T s={11} sel>{uri}</T><Field f={f} k="code" label={t.mfaCode} inputMode="numeric" maxLength={6} rule={code} enter={go} />{error && <ErrorBanner message={error} />}</Col>
    </Dialog>
  );
}
export function SecurityScreen() {
  const { s } = useOwner(), q = useLoad(async () => (await factors()).filter((f) => f.status === 'verified')), operator = s.me?.role === 'SUPER_ADMIN';
  const enroll = async () => {
    const { data, error } = await mfa().enroll({ factorType: 'totp', issuer: productName, friendlyName: 'Authenticator ' + Date.now() });
    if (error) throw error;
    const ok = await openDialog<boolean>((close) => <Setup id={data.id} secret={data.totp.secret} uri={data.totp.uri} close={close} />);
    if (!ok) await mfa().unenroll({ factorId: data.id }); // drop the half-made one
    await q.reload();
  };
  return (
    <Frame title={t.security}>
      <Load of={q}>
        {(list, reload) => (
          <Page max={860}>
            <Card gap={14}>
              <H2>{t.mfaHeading}</H2><T>{operator ? t.mfaRequiredSuperAdmin : t.mfaOptional}</T>
              {!list.length ? <Btn icon="lock_outline" label={t.mfaEnable} onPress={enroll} style={{ alignSelf: 'flex-start' }} /> : (
                <>
                  <Chip label={t.mfaOn} t="success" />
                  {list.map((f) => <Tile key={f.id} lead={<IconTile n="phonelink_lock_outlined" />} title={f.friendly_name ?? t.mfaHeading} sub={fmtDateTime(f.created_at)}
                    trail={!operator && <Btn kind="text" label={t.remove} onPress={async () => { if (!(await ask(t.mfaRemoveConfirm, t.remove))) return; const { error } = await mfa().unenroll({ factorId: f.id }); if (error) throw error; await reload(); }} />} />)}
                </>
              )}
            </Card>
          </Page>
        )}
      </Load>
    </Frame>
  );
}
