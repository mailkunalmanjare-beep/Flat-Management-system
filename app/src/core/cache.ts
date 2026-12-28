import { prefs } from './prefs';

const KEY = 'pages', DAYS = 7, ONE = 300_000, ALL = 1_500_000;
/** A new version of the website may expect other data, so it only takes over what is in ANY_BUILD. */
const ANY_BUILD = ['me', 'tenant-flats'];
/** Forms fill themselves from these: an old copy could be saved over newer settings. */
const NEVER = ['settings', 'razorpay'];
const build = (typeof document !== 'undefined' && document.querySelector?.('script[src*="/index-"]')?.getAttribute('src')) || '';
/** JSON, or null for what JSON would change (a Set, a Date, a file) or what is too big. */
function plain(v: unknown): string | null {
  let ok = true;
  const s = JSON.stringify(v, function (k, x) { const o = this[k]; if (o && typeof o === 'object' && !Array.isArray(o) && Object.getPrototypeOf(o) !== Object.prototype) ok = false; return x; });
  return ok && s !== undefined && s.length <= ONE ? s : null;
}
/** Last data per page for this sign-in (ADR-052): shown at once when a page is opened again, also on the next visit, and refreshed behind it.
    Kept next to the login on this device, for one person; signing out removes it. */
class PageCache {
  private map = new Map<string, unknown>(); private who = ''; private timer: ReturnType<typeof setTimeout> | undefined;
  get = (k: string) => this.map.get(k);
  set = (k: string, v: unknown) => { this.map.delete(k); this.map.set(k, v); if (this.who) { clearTimeout(this.timer); this.timer = setTimeout(() => void this.save(), 500); } };
  /** Empties the memory only. */
  forget = () => { clearTimeout(this.timer); this.map.clear(); this.who = ''; };
  clear = () => { this.forget(); void prefs.set(KEY, null); };
  /** Takes over what this person's last visit left; anybody else's is removed. */
  open = async (who: string) => {
    if (this.who === who) return;
    this.forget(); this.who = who;
    const text = await prefs.get(KEY);
    if (!text || this.who !== who) return;
    try {
      const o = JSON.parse(text);
      if (o.who !== who || Date.now() - o.at > DAYS * 86400000) return void (await prefs.set(KEY, null));
      for (const [k, v] of o.list as [string, unknown][]) if (!this.map.has(k) && (o.build === build || ANY_BUILD.includes(k))) this.map.set(k, v);
    } catch { await prefs.set(KEY, null); }
  };
  save = async () => {
    clearTimeout(this.timer);
    if (!this.who) return;
    const list: string[] = [], operator = (this.map.get('me') as { role?: string } | undefined)?.role === 'SUPER_ADMIN'; let size = 0; // the operator sees every customer: nothing of that stays here
    for (const [k, v] of [...this.map].reverse()) { const s = NEVER.includes(k) || (operator && k !== 'me') ? null : plain(v); if (s && (size += s.length) <= ALL) list.unshift(`[${JSON.stringify(k)},${s}]`); }
    await prefs.set(KEY, `{"who":${JSON.stringify(this.who)},"build":${JSON.stringify(build)},"at":${Date.now()},"list":[${list.join()}]}`);
  };
}
export const pageCache = new PageCache();
