// The pages of one app, with go_router's behaviour (ADR-048): `go` replaces what is open, `push` opens on top of it.
// Websites use the browser's address and history; the phone uses the stack and its back button.
import { Store } from './store';

export type Query = Record<string, string | undefined>;
export type Match<T> = { value: T; id: string; query: Query };

export function matchRoute<T>(table: Record<string, T>, path: string): Match<T> | null {
  const [p, q = ''] = path.split('#')[0].split('?');
  const query = Object.fromEntries(new URLSearchParams(q).entries()) as Query;
  if (Object.hasOwn(table, p)) return { value: table[p], id: '', query };
  for (const k in table) {
    if (!k.endsWith('/:id')) continue;
    const head = k.slice(0, -3);
    if (p.startsWith(head) && p.length > head.length && !p.slice(head.length).includes('/')) return { value: table[k], id: decodeURIComponent(p.slice(head.length)), query };
  }
  return null;
}

export class Nav extends Store {
  stack: { path: string; n: number }[];
  parentOf: (path: string) => string | null = () => null;
  private n = 0;
  constructor(private win: Window | null) {
    super();
    this.stack = [{ path: win ? win.location.pathname + win.location.search : '/', n: 0 }];
    win?.addEventListener('popstate', () => this.set([win.location.pathname + win.location.search]));
  }
  private set(paths: string[], keep = 0) { this.stack = [...this.stack.slice(0, keep), ...paths.map((path) => ({ path, n: ++this.n }))]; this.changed(); }
  get full() { return this.stack[this.stack.length - 1].path; }
  get path() { return this.full.split('?')[0]; }
  /** False: opened on top of another page. */
  get first() { return this.stack.length === 1; }
  go = (path: string) => { if (path === this.full && this.first) return; this.win?.history.pushState(null, '', path); this.set([path]); };
  replace = (path: string) => { this.win?.history.replaceState(null, '', path); this.set([path], this.stack.length - 1); };
  push = (path: string) => { if (this.win) return this.go(path); this.set([path], this.stack.length); };
  /** Back on the phone; false = leave the app. */
  back = (): boolean => {
    if (!this.first) { this.stack = this.stack.slice(0, -1); this.changed(); return true; }
    const up = this.parentOf(this.path);
    if (up) this.go(up);
    return !!up;
  };
}
