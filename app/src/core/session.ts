// Port of core/lib/src/session.dart: the Supabase login plus "who am I" from our server.
import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { AppState, Platform } from 'react-native';
import { ApiClient, ApiFailure } from './api';
import { pageCache } from './cache';
import { apiBase, config } from './config';
import { errorText } from './errors';
import type { Rec } from './money';
import type { SessionStatus } from './redirects';
import { Store } from './store';

const web = Platform.OS === 'web';
/** Reads under row-level security. Writes go to our server through `api`. */
export const db: SupabaseClient = createClient(config.supabaseUrl, config.supabaseKey, {
  auth: { flowType: 'pkce', detectSessionInUrl: web, persistSession: true, autoRefreshToken: true, ...(web ? {} : { storage: AsyncStorage }) },
});
export const api = new ApiClient(apiBase, {
  get: async () => (await db.auth.getSession()).data.session?.access_token ?? null,
  refresh: async () => (await db.auth.refreshSession()).data.session?.access_token ?? null,
});
type Answer = PromiseLike<{ data: any; error: any }>;
/** The rows of a database read; its error is thrown. */
export async function rows<T = Rec>(q: Answer): Promise<T[]> { const { data, error } = await q; if (error) throw error; return data ?? []; }
export async function row<T = Rec>(q: Answer): Promise<T | null> { const { data, error } = await q; if (error) throw error; return data ?? null; }

/** GET /me */
export type Me = { onboarded: boolean; name?: string | null; email?: string | null; phone?: string | null; role?: string | null; organization?: { name: string; brand?: string | null; logoUrl?: string | null } | null; invite?: Rec | null };

export class AppSession extends Store {
  status: SessionStatus = 'loading';
  me: Me | null = null;
  userId = '';
  email: string | null = null;
  authPhone: string | null = null;
  /** What Google (or the sign-up form) told about the person. */
  meta: Rec = {};
  error: string | null = null;
  /** True after opening a password-reset link, until the new password is saved. */
  recovering = false;
  private run = 0;

  constructor(readonly auth = db.auth, readonly server = api) {
    super();
    auth.onAuthStateChange((event) => {
      if (event === 'PASSWORD_RECOVERY') { this.recovering = true; this.changed(); }
      // not inside the callback: the login service waits for it
      if (event !== 'TOKEN_REFRESHED') setTimeout(() => void this.reload(), 0);
    });
    if (!web) AppState.addEventListener('change', (s) => void (s === 'active' ? auth.startAutoRefresh() : auth.stopAutoRefresh()));
  }

  reload = async (): Promise<void> => {
    const run = ++this.run, later = () => run !== this.run;
    const { data } = await this.auth.getSession();
    if (later()) return;
    const user = data.session?.user;
    if (!user) { pageCache.clear(); this.me = null; this.userId = ''; this.error = null; this.status = 'signedOut'; return this.changed(); }
    if (user.id !== this.userId) { this.me = null; await pageCache.open(user.id); if (later()) return; }
    this.userId = user.id; this.email = user.email ?? null; this.authPhone = user.phone || null; this.meta = user.user_metadata ?? {};
    const aal = await this.auth.mfa.getAuthenticatorAssuranceLevel();
    if (later()) return;
    if (aal.data?.currentLevel === 'aal1' && aal.data.nextLevel === 'aal2') { this.status = 'needsMfa'; return this.changed(); }
    const last = pageCache.get('me') as Me | undefined;
    if (!this.me && last?.onboarded) { this.me = last; this.status = 'ready'; this.changed(); } // the last visit's copy: no waiting for the server
    try {
      const me = (await this.server.get('/me')) as Me;
      if (later()) return;
      pageCache.set('me', me); this.me = me; this.error = null; this.status = me.onboarded ? 'ready' : 'needsOnboarding';
    } catch (e) {
      if (later()) return;
      if (e instanceof ApiFailure && e.code === 'ACCOUNT_DISABLED') { pageCache.clear(); this.me = null; }
      // signed in but the server is away: keep the known user, else the loading page shows the message and Retry
      this.error = e instanceof ApiFailure ? e.message : errorText(e);
      this.status = this.me?.onboarded ? 'ready' : 'loading';
    }
    this.changed();
  };
  /** After onboarding or joining: the new token carries org_id and app_role. */
  refreshAfterOnboarding = async () => { const { error } = await this.auth.refreshSession(); if (error) throw error; await this.reload(); };
  setNewPassword = async (password: string) => { const { error } = await this.auth.updateUser({ password }); if (error) throw error; this.recovering = false; this.changed(); };
  setSession = async (refreshToken: string) => { const { error } = await this.auth.refreshSession({ refresh_token: refreshToken }); if (error) throw error; };
  signOut = async () => { await this.auth.signOut(); };
}
