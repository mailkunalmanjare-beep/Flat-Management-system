// Port of resident_app/lib/resident_session.dart: joining the invite, linked flats and the switcher, live badges.
import { ApiFailure } from '../core/api';
import { pageCache } from '../core/cache';
import { watch } from '../core/live';
import type { Rec } from '../core/money';
import type { ResidentStatus } from '../core/redirects';
import { db, row, rows, type AppSession } from '../core/session';
import { Store } from '../core/store';
import { canCheckout } from '../device';

/** Online payment with the owner's Razorpay: websites only, the Android app uses UPI + screenshot (ADR-037). */
export const razorpayOn = (settings?: Rec | null) => canCheckout && settings?.razorpay_key_id != null;
/** ADR-044: the main tenant must add or fix their part of the rent agreement. */
export const agreementNeedsTenant = (a?: Rec | null) => !!a && (a.status === 'WAITING_TENANT' || (a.status === 'REJECTED' && a.fixBy === 'TENANT'));

export class TenantSession extends Store {
  status: ResidentStatus = 'loading';
  error: string | null = null;
  flats: Rec[] = [];
  flatId: string | null = null;
  unread = 0;
  counts = { bills: 0, complaints: 0, notices: 0 };
  /** Badge on Rent agreement (tenants cannot read that table, so it comes from the server). */
  agreementDue = false;
  /** ADR-039: lost every flat (moved out) and was signed out; the login page says so. */
  accessEnded = false;
  /** Goes up when a BILL or PAYMENT notification arrives; Home and Bills load again. */
  moneyTick = 0;
  private stop: (() => void) | null = null;
  private off: () => void;
  private busy = false;
  private again = false;
  private joined = false;
  private ownerOnce: Promise<Rec | null> | null = null;

  constructor(readonly app: AppSession) { super(); this.off = app.listen(() => void this.sync()); void this.sync(); }
  dispose() { this.off(); this.stop?.(); this.stop = null; }

  get api() { return this.app.server; }
  get me() { return this.app.me; }
  get userId() { return this.app.userId; }
  /** ADR-033: tenants' e-mails are internal, so show the mobile number. */
  get signedInAs() { return this.me?.phone ?? this.app.authPhone ?? ''; }
  get flat(): Rec | undefined { return this.flats.find((f) => f.flat_id === this.flatId); }
  get isPrimary() { return this.flat?.relation === 'PRIMARY'; }
  get occupantId(): string { return this.flat?.occupant_id ?? ''; }

  selectFlat = (id: string) => { this.flatId = id; this.changed(); void this.refreshCounts(); };
  flatLabel(f?: Rec): string {
    const x = f?.flats;
    return x ? `${x.blocks?.name ? x.blocks.name + '-' : ''}${x.number} · ${x.properties?.name ?? ''}` : '—';
  }
  /** The landlord: name, phone, organization. Loaded once per sign-in. */
  owner = (): Promise<Rec | null> => (this.ownerOnce ??= this.api.get('/resident/owner').catch(() => { this.ownerOnce = null; return null; }));

  private async refreshAgreement(flat: string) {
    let due = false;
    try { if (this.isPrimary) due = agreementNeedsTenant((await this.api.get('/resident/rent-agreement', { flatId: flat })).agreement); } catch { return; } // keep the last known badge
    if (flat === this.flatId) { this.agreementDue = due; this.changed(); }
  }
  /** Menu badges: unpaid bills, open complaints, unread notices of the chosen flat. */
  refreshCounts = async () => {
    const occupant = this.occupantId, flat = this.flatId;
    if (!occupant || !flat) return;
    void this.refreshAgreement(flat);
    try {
      const [b, c, n] = await Promise.all([
        rows(db.from('invoices').select('id').eq('occupant_id', occupant).in('status', ['UNPAID', 'PARTIAL', 'OVERDUE'])),
        rows(db.from('complaints').select('id').eq('flat_id', flat).in('status', ['OPEN', 'IN_PROGRESS', 'REOPENED'])),
        rows(db.from('notices').select('id, notice_reads(user_id)').limit(200)),
      ]);
      if (flat !== this.flatId) return;
      this.counts = { bills: b.length, complaints: c.length, notices: n.filter((x) => !x.notice_reads.length).length };
      this.changed();
    } catch { /* badges only */ }
  };
  refreshUnread = async () => {
    const { count, error } = await db.from('notifications').select('id', { count: 'exact', head: true }).is('read_at', null);
    if (error) throw error;
    this.unread = count ?? 0;
    this.changed();
  };

  private async sync(): Promise<void> {
    if (this.busy) { this.again = true; return; }
    this.busy = true;
    try {
      do { this.again = false; await this.step(); } while (this.again);
    } finally { this.busy = false; }
    this.changed();
  }
  private async step() {
    const a = this.app;
    if (a.status === 'loading') this.status = 'loading';
    else if (a.status === 'signedOut') {
      this.status = 'signedOut'; this.flats = []; this.flatId = null; this.joined = false; this.ownerOnce = null; this.unread = 0; this.agreementDue = false;
      this.counts = { bills: 0, complaints: 0, notices: 0 };
      this.stop?.(); this.stop = null;
    } else if (a.status === 'needsMfa') this.status = 'notResident';
    else if (a.status === 'needsOnboarding') {
      // first sign-in: match the invite; then a fresh token carries org_id and app_role, and the session calls back here
      if (await this.join()) await a.refreshAfterOnboarding().catch((e) => { this.status = 'error'; this.error = e?.message ?? ''; });
    } else if (a.me?.role !== 'RESIDENT') this.status = 'notResident';
    else {
      const last = pageCache.get('tenant-flats') as Rec[] | undefined;
      if (this.status !== 'ready' && last?.length) { this.flats = last; if (!this.flat) this.flatId = last[0].flat_id; this.status = 'ready'; this.changed(); void this.refreshCounts(); }
      if (!this.joined) await this.join(true); // invites for more flats
      await this.loadFlats();
    }
  }
  private async join(quiet = false): Promise<boolean> {
    try { await this.api.post('/resident/join'); this.joined = true; return true; } catch (e) {
      this.joined = true;
      if (!quiet) { this.status = e instanceof ApiFailure && e.code === 'NO_INVITE' ? 'noInvite' : 'error'; this.error = (e as Error).message; }
      return false;
    }
  }
  private async loadFlats() {
    try {
      this.flats = await rows(db.from('user_flats').select('flat_id, relation, occupant_id, flats(number, properties(name), blocks(name))').eq('user_id', this.userId).order('created_at'));
      pageCache.set('tenant-flats', this.flats);
      if (!this.flats.length) { this.accessEnded = true; this.status = 'loading'; setTimeout(() => void this.app.signOut(), 0); return; }
      this.accessEnded = false;
      if (!this.flat) this.flatId = this.flats[0].flat_id;
      await this.refreshUnread();
      this.status = 'ready';
      void this.refreshCounts();
      this.stop ??= watch('notifications', 'user_id', this.userId, (n) => {
        this.unread++;
        if (n.type === 'BILL' || n.type === 'PAYMENT') this.moneyTick++;
        void this.refreshCounts();
        this.changed();
      });
    } catch (e) { if (this.status !== 'ready') { this.status = 'error'; this.error = (e as Error)?.message ?? String(e); } }
  }
  /** From the "no invite" page, after the owner sent one. */
  retry = async () => { this.status = 'loading'; this.changed(); this.joined = false; await this.app.reload(); };
  signOut = () => this.app.signOut();
}
export { db, row, rows };
export type { Rec };
