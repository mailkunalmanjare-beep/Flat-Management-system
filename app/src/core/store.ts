import { useSyncExternalStore } from 'react';

/** Flutter's ChangeNotifier: change fields, call changed(), and every component that used it draws again. */
export class Store {
  private v = 0;
  private subs = new Set<() => void>();
  listen = (f: () => void) => { this.subs.add(f); return () => void this.subs.delete(f); };
  version = () => this.v;
  changed = () => { this.v++; for (const f of [...this.subs]) f(); };
}
export function use<T extends Store>(s: T): T { useSyncExternalStore(s.listen, s.version, s.version); return s; }
