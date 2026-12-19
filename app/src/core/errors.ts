import { ApiFailure } from './api';

/** Set by the tenant app when the language changes. */
export const errorWords = { offline: 'Could not reach the server. Check your connection and try again.', generic: 'Something went wrong. Please try again.' };
export const isOffline = (e: any) => e?.code === 'NETWORK' || /Network request failed|Failed to fetch|NetworkError|AuthRetryableFetch|fetch failed|Load failed|Unable to resolve host/i.test(`${e?.name} ${e?.message}`);
/** Messages of our server, the database and the login service are shown as they are; anything else is a fault of ours. */
export function errorText(e: any): string {
  if (isOffline(e)) return errorWords.offline;
  if (e instanceof ApiFailure || e?.__isAuthError || (typeof e?.message === 'string' && typeof e?.code === 'string')) return e.message || errorWords.generic;
  if (__DEV__) console.warn(e);
  return errorWords.generic;
}
