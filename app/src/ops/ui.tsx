// Port of ops_web/lib/screens/common.dart: the operator's page frame, waiting badges, and "why?" for every support action.
import React, { createContext, useContext, useEffect, type ReactNode } from 'react';
import type { Rec } from '../core/money';
import type { Nav } from '../core/nav';
import { api, type AppSession } from '../core/session';
import { Store, use } from '../core/store';
import t from '../l10n/ops';
import { Chip, T } from '../ui/base';
import { Field, FormDialog, useForm } from '../ui/form';
import { D } from '../ui/icons';
import { Loaded, type Loading } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { useNav, usePage } from '../ui/routes';
import { Page, Shell } from '../ui/shell';

export { t, Page };
export const OpsCtx = createContext<AppSession>(null as any);
export const useOps = (): { s: AppSession; nav: Nav } => ({ s: useContext(OpsCtx), nav: useNav() });

/** ADR-043, ADR-044: what waits for the operator (menu badges), read at most once a minute and after every decision. */
class Waiting extends Store {
  police = 0; agreements = 0;
  private at = 0;
  load = async (fresh = false) => {
    if (!fresh && Date.now() - this.at < 60000) return;
    this.at = Date.now();
    const n = (what: string) => api.get(`/ops/${what}/waiting`).then((r) => Number(r.count) || 0, () => { this.at = 0; return 0; });
    [this.police, this.agreements] = await Promise.all([n('police-verifications'), n('rent-agreements')]);
    this.changed();
  };
}
export const waiting = new Waiting();

export function Frame({ title, subtitle, actions, back, children }: { title: string; subtitle?: string; actions?: ReactNode; back?: [label: string, path: string]; children: ReactNode }) {
  const { s, nav } = useOps(), { path } = usePage(), w = use(waiting);
  useEffect(() => { void waiting.load(); }, [path]);
  const item = (d: string, label: string, to: string, n = 0) => ({ d, label, path: to, badge: n > 0 ? String(n) : null });
  return (
    <Shell brand={t.appName} path={path} go={nav.go} title={title} subtitle={subtitle} actions={actions} back={back && { label: '← ' + back[0], onPress: () => nav.go(back[1]) }}
      menu={[
        item(D.dashboard, t.navDashboard, '/'), item(D.properties, t.navOrganizations, '/organizations'), item(D.mail, t.navOwnerInvites, '/owner-invites'), item(D.file, t.navPolice, '/police', w.police), item(D.file, t.navAgreements, '/agreements', w.agreements),
        item(D.occupants, t.navUsers, '/users'), item(D.notices, t.navAnnouncements, '/announcements'), item(D.invoices, t.navPlans, '/plans'), item(D.settings, t.navJobs, '/jobs'),
      ]}
      general={[{ d: D.logout, label: t.signOut, path: '#logout', onPress: s.signOut }]}>{children}</Shell>
  );
}
export const Load = <X,>({ of, children }: { of: Loading<X>; children: (d: X, reload: () => Promise<void>) => ReactNode }) => <Loaded of={of} retry={t.tryAgain}>{children}</Loaded>;

/** ADR-041: every support action asks why (kept in the audit log). True when it was done. */
export const askReason = async (p: { title: string; body: string; danger?: boolean; send: (reason: string) => Promise<unknown> }) => !!(await openDialog((close) => <Reason {...p} close={close} />));
function Reason({ title, body, danger = true, send, close }: { title: string; body: string; danger?: boolean; send: (reason: string) => Promise<unknown>; close: (v?: any) => void }) {
  const f = useForm({ reason: '' });
  return <FormDialog title={title} saveLabel={title} danger={danger} close={close} f={f} save={() => send(f.v.reason.trim())}><T>{body}</T><Field f={f} k="reason" label={t.reason} placeholder={t.reasonHint} lines={2} maxLength={300} autoFocus rule={required} /></FormDialog>;
}
export const required = (v: unknown) => (v == null || !String(v).trim()) && t.required;
export const OrgStatus = ({ s }: { s?: string | null }) => <Chip label={s === 'ACTIVE' ? t.active : t.suspended} t={s === 'ACTIVE' ? 'success' : 'danger'} />;
export const joined = (...x: unknown[]) => x.filter(Boolean).join(' · ');
export const PLANS = ['FREE', 'BASIC', 'PRO', 'PREMIUM'];
export const planOptions = (plans: Rec[]) => plans.map((p) => ({ value: p.code as string, label: `${p.name} (${p.code})` }));
