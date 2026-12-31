// A demo build (EXPO_PUBLIC_DEMO=tenant|owner|ops): the real screens with made-up data, for looking at them without an account.
import { demo, sampleFetch } from './server';
demo.who = process.env.EXPO_PUBLIC_DEMO as typeof demo.who;
demo.caretaker = demo.who === 'owner' && typeof window !== 'undefined' && /caretaker/.test(window.location?.search ?? ''); // http://localhost:6823/?caretaker
const real = globalThis.fetch;
globalThis.fetch = ((i: any, o?: any) => (/\/(auth|rest|functions)\/v1\/|files\.test/.test(typeof i === 'string' ? i : (i.url ?? String(i))) ? sampleFetch(i, o) : real(i, o))) as typeof fetch;
setTimeout(() => void require('../core/session').db.auth.refreshSession({ refresh_token: 'sample' }), 0);
