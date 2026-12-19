// Where each app's user may be, given the session (ports of redirectFor in the three routers).
export type SessionStatus = 'loading' | 'signedOut' | 'needsMfa' | 'needsOnboarding' | 'ready';
export type ResidentStatus = 'loading' | 'signedOut' | 'noInvite' | 'notResident' | 'error' | 'ready';
export type OpsStatus = 'loading' | 'signedOut' | 'notOperator' | 'ready';
const at = (gate: string, path: string) => (path === gate ? null : gate);
const open = ['/login', '/forgot-password'];

export function ownerRedirect(s: SessionStatus, recovering: boolean, path: string): string | null {
  if (recovering) return at('/reset-password', path);
  if (s === 'loading') return at('/loading', path);
  if (s === 'signedOut') return open.includes(path) ? null : '/login';
  if (s === 'needsMfa') return at('/mfa', path);
  if (s === 'needsOnboarding') return at('/onboarding', path);
  return [...open, '/onboarding', '/loading', '/reset-password', '/mfa'].includes(path) ? '/' : null;
}
export function tenantRedirect(s: ResidentStatus, path: string): string | null {
  if (s === 'ready') return ['/login', '/no-access', '/loading'].includes(path) ? '/' : null;
  return at(s === 'loading' ? '/loading' : s === 'signedOut' ? '/login' : '/no-access', path);
}
export const opsStatus = (s: SessionStatus, role?: string | null): OpsStatus =>
  s === 'loading' ? 'loading' : s === 'signedOut' || s === 'needsMfa' ? 'signedOut' : s === 'ready' && role === 'SUPER_ADMIN' ? 'ready' : 'notOperator';
export function opsRedirect(s: OpsStatus, path: string): string | null {
  const gates = { loading: '/loading', signedOut: '/login', notOperator: '/not-operator' };
  return s === 'ready' ? (Object.values(gates).includes(path) ? '/' : null) : at(gates[s], path);
}
