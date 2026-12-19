// Public settings only. The publishable key is meant to be in the app; row-level security protects the data.
import { Platform } from 'react-native';

export const config = {
  supabaseUrl: process.env.EXPO_PUBLIC_SUPABASE_URL ?? 'https://zjycdbtlbmyapgwlhzul.supabase.co',
  supabaseKey: process.env.EXPO_PUBLIC_SUPABASE_KEY ?? 'sb_publishable_7tZ2k1Ke-7nqpXb10lk49w_FoEbOlwt',
  /** Where tenants sign in (the owner website's "Resident" choice goes there). */
  residentAppUrl: process.env.EXPO_PUBLIC_RESIDENT_APP_URL ?? 'https://flatapp-resident.vercel.app',
  /** Where owners sign in (in the operator's invite message). */
  adminSiteUrl: process.env.EXPO_PUBLIC_ADMIN_SITE_URL ?? 'https://flatapp-admin-three.vercel.app',
  /** Where the operator signs in (the owner website's "Operator" choice goes there). */
  opsSiteUrl: 'https://flatapp-ops.vercel.app',
  /** The one operator login (Supabase Auth): its page asks only for the password (ADR-041). An address on our own site, so nobody can receive its mail. */
  operatorLogin: 'operator@flatapp-ops.vercel.app',
};
export const apiBase = `${config.supabaseUrl}/functions/v1/api/v1`;
/** Google sign-in and e-mail links come back to the Android app with this address; websites use their own. */
export const appLink = Platform.OS === 'web' ? null : 'in.roomsone.app://login-callback';
