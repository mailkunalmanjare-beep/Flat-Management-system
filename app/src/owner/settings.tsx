// Port of admin_web/lib/screens/settings_screens.dart (P1-SET-01..05, P1-BILL-02): organization and branding, billing rules, plan, audit log.
import React, { useState } from 'react';
import { Image, View } from 'react-native';
import { apiBase } from '../core/config';
import { fmtDate, fmtDateTime, inr } from '../core/format';
import type { Rec } from '../core/money';
import { Rules } from '../core/rules';
import { api, db, row, rows } from '../core/session';
import { ChoiceChip, Btn, Card, Chip, Col, EmptyState, H2, Row, Spinner, T } from '../ui/base';
import { PillTabs, Table } from '../ui/data';
import { Field, FormDialog, PasswordField, SelectField, Toggle, useForm } from '../ui/form';
import { D, Ic, LineIcon } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { act, openDialog, toast } from '../ui/overlay';
import { C, productName, usePhone } from '../ui/theme';
import { parseOffsets } from './flat';
import { UpiQrCard } from './proofs';
import { LanguagePicker } from '../ui/language';
import { LANGUAGES, type Lang } from '../core/lang';
import { RegisterTab } from './register';
import { amount, amountOf, counts, Fact, Facts, FieldRow, Filter, Frame, Load, options, Page, pickAndUpload, required, Section, t, useOwner } from './ui';

async function load() {
  const month = new Date(); month.setDate(1); month.setHours(0, 0, 0, 0);
  const n = async (q: PromiseLike<{ count: number | null; error: any }>) => { const r = await q; if (r.error) throw r.error; return r.count ?? 0; };
  const [settings, org, plans, audit, flats, messages, properties] = await Promise.all([
    row(db.from('org_settings').select().single()), row(db.from('organizations').select('id,name,plan_code,plan_valid_till,status').single()), rows(db.from('plans').select('*,plan_features(feature)').order('price_per_flat')),
    rows(db.from('audit_logs').select().order('at', { ascending: false }).limit(100)), // OWNER_ADMIN only, like message_logs: a sub-admin simply sees empty lists
    n(db.from('flats').select('id', { count: 'exact', head: true }).is('deleted_at', null)), n(db.from('message_logs').select('id', { count: 'exact', head: true }).in('channel', ['SMS', 'WHATSAPP']).gte('created_at', month.toISOString())),
    rows(db.from('properties').select('id,name,main_meter').is('deleted_at', null).order('name')),
  ]);
  return { settings: settings!, org: org!, plans, audit, flats, messages, properties };
}
export function SettingsScreen() {
  const { s } = useOwner(), [tab, setTab] = useState(0), q = useLoad(load, 'settings', { keep: true });
  return (
    <Frame title={t.navSettings}>
      <Load of={q}>
        {(d, reload) => (
          <Page>
            <PillTabs labels={[t.organization, t.billingRules, t.regTab, t.subscription, t.auditLog]} selected={tab} onSelect={setTab} />
            {tab === 0 && <LanguageCard s={d.settings} onSaved={reload} />}
            {tab === 0 && <OrgTab org={d.org} settings={d.settings} onSaved={async () => { await Promise.all([reload(), s.reload()]); }} />}
            {tab === 1 && <><RulesTab s={d.settings} onSaved={reload} /><MainMeters list={d.properties} onSaved={reload} /></>}{tab === 2 && <RegisterTab />}{tab === 3 && <Plan {...d} />}{tab === 4 && <Audit list={d.audit} />}
          </Page>
        )}
      </Load>
    </Frame>
  );
}
/** P1-I18N-01 the language of the app; P1-NOT-07 the language of messages to tenants. Both are saved at once. */
function LanguageCard({ s, onSaved }: { s: Rec; onSaved: () => Promise<void> }) {
  const set = async (language: Lang) => { await api.put('/settings/message-language', { language }); counts.language = language; toast(t.saved); await onSaved(); };
  return (
    <Card gap={10}>
      <H2>{t.languageHelp}</H2><LanguagePicker />
      <H2>{t.messageLanguage}</H2><Row wrap gap={8}>{LANGUAGES.map((l) => <ChoiceChip key={l.value} testID={'message-' + l.value} label={l.label} on={l.value === (s.message_language ?? 'en')} onPress={() => void act(() => set(l.value))} />)}</Row><T s={13} c={C.textMuted}>{t.messageLanguageHelp}</T>
    </Card>
  );
}
/** P3-OPR-06: which buildings have the owner's main meter over the tenants' sub-meters. */
function MainMeters({ list, onSaved }: { list: Rec[]; onSaved: () => Promise<void> }) {
  const set = async (p: Rec, on: boolean) => { await api.put(`/properties/${p.id}/main-meter`, { on }); toast(t.saved); await onSaved(); };
  return (
    <Card gap={6}>
      <H2>{t.mainMeter}</H2><T s={13} c={C.textMuted}>{t.mainHelp}</T>
      {list.map((p) => <Toggle key={p.id} on={!!p.main_meter} label={p.name} onChange={(on) => void act(() => set(p, on))} />)}
      {!list.length && <T c={C.textMuted}>{t.mainNoProperties}</T>}
    </Card>
  );
}
function Plan({ org, plans, flats, messages }: { org: Rec; plans: Rec[]; flats: number; messages: number }) {
  const now = plans.find((p) => p.code === org.plan_code) ?? plans[0];
  return (
    <>
      {now && <Card><Facts><Fact label={t.currentPlan} value={now.name} /><Fact label={t.validTill} value={fmtDate(org.plan_valid_till)} /><Fact label={t.flatsUsed} value={now.max_flats == null ? String(flats) : `${flats} / ${now.max_flats}`} /><Fact label={t.messagesUsed} value={`${messages} / ${now.monthly_messages}`} /></Facts></Card>}
      <Section title={t.plans} />
      <Row wrap gap={16} style={{ alignItems: 'stretch' }}>
        {plans.map((p) => (
          <Filter key={p.code} w={260}><Card gap={10} style={{ flex: 1 }}>
            <Ic n={p.code === org.plan_code ? 'check_circle_outline' : 'workspace_premium_outlined'} size={26} color={C.primary} /><View><T s={16} w={600}>{p.name}</T><T s={13} c={C.textMuted}>{t.planCaption(inr(p.price_per_flat), p.max_flats ?? t.unlimited, p.monthly_messages)}</T></View>
            <Row wrap gap={4}>{(p.plan_features ?? []).map((x: Rec) => <Chip key={x.feature} label={t.enumLabel(x.feature)} t="primary" />)}</Row>
          </Card></Filter>
        ))}
      </Row>
      <T s={13} c={C.textMuted}>{t.upgradeHelp}</T>
    </>
  );
}
const SKIP = ['updated_at', 'version', 'created_at', 'id', 'org_id'], word = (v: unknown) => (v == null ? '—' : typeof v === 'object' ? JSON.stringify(v) : String(v));
/** "status: UNPAID → PAID, amount_paid: 0 → 5000" (only changed fields). */
export function auditDiff(a: Rec): string {
  const x = a.before ?? {}, y = a.after ?? {};
  return [...new Set([...Object.keys(x), ...Object.keys(y)])].filter((k) => !SKIP.includes(k) && word(x[k]) !== word(y[k])).map((k) => `${k}: ${word(x[k])} → ${word(y[k])}`).join(', ');
}
function Audit({ list }: { list: Rec[] }) {
  const phone = usePhone();
  if (!list.length) return <EmptyState icon="history" message={t.noAudit} />;
  return <Table phoneTitle={1} phoneTrailing={2} flex={[3, 2, 2, 7]} columns={[t.date, t.entity, t.action, t.changes]} rows={list.map((a) => [fmtDateTime(a.at), t.enumLabel(a.entity.toUpperCase()) === a.entity.toUpperCase() ? a.entity : t.enumLabel(a.entity.toUpperCase()), t.enumLabel(a.action), <T max={phone ? 6 : 2}>{auditDiff(a)}</T>])} />;
}

/** P1-SET-01 business name + P1-SET-05 branding (owner only): one PUT /organization. */
function OrgTab({ org, settings, onSaved }: { org: Rec; settings: Rec; onSaved: () => Promise<void> }) {
  const { s } = useOwner(), owner = s.me?.role === 'OWNER_ADMIN', f = useForm({ org: org.name ?? '', brand: settings.brand_name ?? '', logo: settings.logo_key ?? null, logoUrl: s.me?.organization?.logoUrl ?? null });
  const upload = async () => { const x = await pickAndUpload('logos', { images: true, max: 2 * 1024 * 1024, tooLarge: t.logoTooLarge }); if (x) f.set({ logo: x.key, logoUrl: (await api.get('/files/download-url', { key: x.key })).url }); };
  const save = async () => {
    if (!f.ok()) return;
    // a sub-admin's save (refused by the server anyway) must not clear the brand
    await api.put('/organization', { name: f.v.org.trim(), ...(owner ? { brandName: f.v.brand.trim(), logoKey: f.v.logo } : {}) });
    toast(t.saved); await onSaved();
  };
  return (
    <>
      <Card><Field f={f} k="org" label={t.organizationName} rule={required} /></Card>
      {owner && (
        <Card testID="brandingCard" gap={14}>
          <View><H2>{t.branding}</H2><T s={13} c={C.textMuted}>{t.brandingHelp(productName)}</T></View><Field f={f} k="brand" label={t.brandName} placeholder={t.brandNameHint} rule={(v) => v.trim().length > 60 && t.rangeRule(1, 60)} /><T w={500}>{t.logo}</T>
          <Row wrap gap={12}>
            <View style={{ width: 64, height: 64, borderRadius: 14, overflow: 'hidden', alignItems: 'center', justifyContent: 'center', backgroundColor: f.v.logoUrl ? '#fff' : C.primary }}>{f.v.logoUrl ? <Image source={{ uri: f.v.logoUrl }} accessibilityLabel={t.logo} resizeMode="contain" style={{ width: 64, height: 64 }} /> : <LineIcon d={D.house} size={30} color="#fff" stroke={1.8} />}</View>
            <Btn kind="outlined" icon="upload_outlined" label={t.uploadLogo} onPress={upload} />{f.v.logo && <Btn kind="text" label={t.remove} onPress={() => f.set({ logo: null, logoUrl: null })} />}
          </Row>
          <T s={13} c={C.textMuted}>{t.logoRule}</T>
        </Card>
      )}
      <Btn icon="check" label={t.save} style={{ alignSelf: 'flex-start' }} onPress={save} />
    </>
  );
}

const BANK = ['accountName', 'accountNumber', 'ifsc', 'bankName', 'branch'] as const;
const whole = (min: number, max: number) => (v: string) => (!/^\d+$/.test(v.trim()) || +v < min || +v > max) && t.rangeRule(min, max);
/** Billing rules + reminders + invoice details in one form (one PUT /settings). */
function RulesTab({ s, onSaved }: { s: Rec; onSaved: () => Promise<void> }) {
  const f = useForm<Rec>(() => ({
    dueDay: String(s.due_day), lead: String(s.lead_days), grace: String(s.grace_days), feeType: s.late_fee_type, fee: String(s.late_fee_value), offsets: (s.reminder_offsets ?? []).join(', '), reminders: s.reminders_enabled, partial: s.allow_partial_payments,
    invPrefix: s.invoice_prefix, rcpPrefix: s.receipt_prefix, upi: s.upi_id ?? '', ...Object.fromEntries(BANK.map((k) => [k, s.bank_details?.[k] ?? ''])),
  })), v = f.v;
  const save = async () => {
    if (!f.ok()) return;
    const x = f.v;
    await api.put('/settings', {
      dueDay: +x.dueDay, leadDays: +x.lead, graceDays: +x.grace, lateFeeType: x.feeType, lateFeeValue: amountOf(x.fee), reminderOffsets: parseOffsets(x.offsets), remindersEnabled: x.reminders, allowPartialPayments: x.partial,
      invoicePrefix: x.invPrefix.trim(), receiptPrefix: x.rcpPrefix.trim(), upiId: x.upi.trim(), bankDetails: Object.fromEntries(BANK.filter((k) => x[k].trim()).map((k) => [k, x[k].trim()])),
    });
    toast(t.saved); await onSaved();
  };
  const prefix = (x: string) => !Rules.prefix(x.trim()) && t.invalidPrefix;
  return (
    <>
      <Card gap={14}>
        <H2>{t.billingRules}</H2>
        <FieldRow><Field f={f} k="dueDay" label={t.dueDay} inputMode="numeric" rule={whole(1, 28)} /><Field f={f} k="lead" label={t.leadDays} inputMode="numeric" rule={whole(0, 20)} /><Field f={f} k="grace" label={t.graceDays} inputMode="numeric" rule={whole(0, 30)} /></FieldRow>
        <FieldRow><SelectField f={f} k="feeType" label={t.lateFee} options={options(['NONE', 'FIXED', 'PERCENT'])} /><Field f={f} k="fee" label={v.feeType === 'PERCENT' ? t.lateFeePercent : t.lateFeeAmount} inputMode="decimal" rule={amount(true)} /></FieldRow>
        <Toggle on={v.partial} label={t.allowPartial} onChange={(partial) => f.set({ partial })} />
      </Card>
      <Card gap={10}><H2>{t.reminders}</H2><Toggle on={v.reminders} label={t.remindersOn} onChange={(reminders) => f.set({ reminders })} /><Field f={f} k="offsets" label={t.reminderOffsets} placeholder="-3, 0, 3, 7" rule={(x) => !parseOffsets(x) && t.offsetsRule} /></Card>
      <Card gap={14}>
        <H2>{t.invoiceDetails}</H2>
        <FieldRow><Field f={f} k="invPrefix" label={t.invoicePrefix} rule={prefix} /><Field f={f} k="rcpPrefix" label={t.receiptPrefix} rule={prefix} /><Field f={f} k="upi" label={t.upiId} autoCapitalize="none" rule={(x) => !Rules.upi(x.trim()) && t.invalidUpi} /></FieldRow>
        <FieldRow><Field f={f} k="accountName" label={t.accountName} /><Field f={f} k="accountNumber" label={t.accountNumber} inputMode="numeric" /></FieldRow>
        <FieldRow><Field f={f} k="ifsc" label={t.ifsc} autoCapitalize="characters" /><Field f={f} k="bankName" label={t.bankName} /><Field f={f} k="branch" label={t.branch} /></FieldRow>
      </Card>
      <UpiQrCard qrKey={s.upi_qr_key ?? null} /><Btn icon="check" label={t.save} style={{ alignSelf: 'flex-start' }} onPress={save} /><RazorpayCard />
    </>
  );
}
/** ADR-030: the owner connects their own Razorpay account, so online rent lands with them. Secrets go to the server (Supabase Vault) and are never read back. */
function RazorpayCard() {
  const q = useLoad(() => api.get('/settings/razorpay'), 'razorpay', { keep: true });
  return (
    <Card gap={12}>
      <H2>{t.razorpayTitle}</H2><T c={C.textMuted}>{t.razorpayHelp}</T>
      {!q.data && !q.error && <Spinner pad={8} />}{q.error && <Btn kind="text" label={t.retry} onPress={q.reload} />}
      {q.data && (
        <Col gap={10}>
          <Row gap={8}><Ic n={q.data.connected ? 'check_circle' : 'info_outline'} size={20} color={q.data.connected ? C.success : C.warning} /><View style={{ flex: 1 }}><T>{q.data.connected ? t.razorpayConnected(q.data.keyId) : t.razorpayNotConnected}</T></View></Row>
          <T sel>{`${t.razorpayWebhookUrl}: ${hookUrl(q.data.webhookPath)}`}</T>
          <Btn kind="outlined" icon="link" style={{ alignSelf: 'flex-start' }} label={q.data.connected ? t.razorpayChange : t.razorpayConnect} onPress={() => void openDialog((close) => <Connect keyId={q.data!.keyId ?? ''} close={close} />).then((ok) => (ok ? q.reload() : undefined))} />
        </Col>
      )}
    </Card>
  );
}
/** The server says the path from its own origin. */
const hookUrl = (path: string) => new URL(path, apiBase).toString();
function Connect({ keyId, close }: { keyId: string; close: (v?: any) => void }) {
  const f = useForm({ keyId, secret: '', hook: '' });
  return (
    <FormDialog title={t.razorpayConnect} close={close} f={f} save={() => api.put('/settings/razorpay', { keyId: f.v.keyId.trim(), keySecret: f.v.secret.trim(), webhookSecret: f.v.hook.trim() })}>
      <Field f={f} k="keyId" label={t.razorpayKeyId} autoCapitalize="none" rule={(v) => !/^rzp_(test|live)_[A-Za-z0-9]+$/.test(v.trim()) && t.razorpayKeyId} /><PasswordField f={f} k="secret" label={t.razorpayKeySecret} rule={required} /><PasswordField f={f} k="hook" label={t.razorpayWebhookSecret} rule={required} />
    </FormDialog>
  );
}
