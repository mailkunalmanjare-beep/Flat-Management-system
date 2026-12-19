import { useEffect } from 'react';
import { db } from './session';

/** Calls `on` for every new row (Realtime; row-level security applies); returns the function that stops it. */
export function watch(table: string, column: string, value: string, on: (row: any) => void, event: 'INSERT' | '*' = 'INSERT') {
  const ch = db.channel(`${table}-${value}-${Math.random().toString(36).slice(2)}`).on('postgres_changes' as any, { event, schema: 'public', table, filter: `${column}=eq.${value}` }, (c: any) => on(c.new)).subscribe();
  return () => void db.removeChannel(ch);
}
export function useLive(table: string, column: string, value: string, on: () => void) { useEffect(() => watch(table, column, value, on), [table, column, value]); }
