// The sample data behind the app's real screens, in place of `fetch`: for tests and for looking at every screen without an account.
import { today } from '../core/format';
import type { Rec } from '../core/money';
import { CARETAKER, caretakerCash, caretakerHome, caretakersApi, roomPicture } from './caretaker';
import { opsApi } from './ops';
import { ownerApi, ownerDashboard, ownerSave, sampleOwner } from './owner';
import { tenantApi, tenantTables, USER } from './tenant';

/** Who is signed in, the owner's data as changed so far, answers a test changes by path ("/me", "invoices"), "no internet", and every write that was sent. */
export const demo = { who: 'tenant' as 'tenant' | 'owner' | 'ops', /** Signed in as the owner's caretaker. */ caretaker: false, signedIn: true, fail: false, owner: sampleOwner(), answers: {} as Record<string, unknown>, sent: [] as { method: string; path: string; body: any }[] };
export const resetDemo = (who: typeof demo.who = 'tenant') => Object.assign(demo, { who, caretaker: false, signedIn: true, fail: false, owner: sampleOwner(), answers: {}, sent: [] });

const b64 = (o: unknown) => btoa(JSON.stringify(o)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '');
const userId = () => (demo.caretaker ? CARETAKER.id : USER);
function session() {
  const exp = Math.floor(Date.now() / 1000) + 86400, at = new Date().toISOString();
  return {
    access_token: `${b64({ alg: 'HS256', typ: 'JWT' })}.${b64({ sub: userId(), exp, aal: 'aal2' })}.c2ln`, refresh_token: 'sample', token_type: 'bearer', expires_in: 86400, expires_at: exp,
    user: { id: userId(), aud: 'authenticated', email: 'sample@example.com', app_metadata: {}, user_metadata: {}, created_at: at, factors: [{ id: 'f1', friendly_name: 'Authenticator 1765432100000', factor_type: 'totp', status: 'verified', created_at: at, updated_at: at }] },
  };
}
/** The filters the screens rely on; everything else in the sample already belongs to this person. */
function keep(r: Rec, k: string, f: string): boolean {
  if (!(k in r)) return true;
  const v = String(r[k]), list = (x: string) => x.slice(1, -1).split(',').map((s) => s.replaceAll('"', ''));
  if (f.startsWith('eq.')) return v === f.slice(3);
  if (f.startsWith('neq.')) return v !== f.slice(4);
  if (f.startsWith('in.')) return list(f.slice(3)).includes(v);
  if (f.startsWith('not.in.')) return !list(f.slice(7)).includes(v);
  return true;
}
const FILTERS = ['id', 'status', 'doc_type'], OWNER = [...FILTERS, 'code', 'kyc_status', 'kind', 'flat_id', 'property_id', 'invoice_id', 'complaint_id', 'occupant_id'];

export async function sampleFetch(input: any, init: any = {}): Promise<Response> {
  const url = new URL(typeof input === 'string' ? input : (input.url ?? String(input))), p = url.pathname, method = init.method ?? 'GET', q = Object.fromEntries(url.searchParams.entries());
  const answer = (status: number, body?: unknown, count = 0) => new Response(body === undefined || status === 204 ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Content-Range': `*/${count}` } });
  if (demo.fail) throw new TypeError('Network request failed');
  if (p.includes('/auth/v1/')) {
    if (p.endsWith('/token') && url.search.includes('grant_type=password')) demo.caretaker = false;
    if (p.endsWith('/token')) return demo.signedIn || url.search.includes('grant_type=refresh_token') ? answer(200, session()) : answer(400, { code: 'invalid_credentials', msg: 'Invalid login credentials' });
    return p.endsWith('/user') ? answer(200, session().user) : answer(200, {});
  }
  if (p.includes('/rest/v1/')) {
    const table = p.split('/rest/v1/')[1], accept = new Headers(init.headers).get('accept') ?? '', owner = demo.who !== 'tenant';
    if (table === 'rpc/dashboard_summary') return answer(200, demo.answers[table] ?? { ...ownerDashboard, flats: demo.owner.flats.length, occupied: demo.owner.flats.filter((f) => f.status === 'OCCUPIED').length, properties: demo.owner.properties.length });
    if (table === 'invoices' && q.deleted_at) return answer(400, { code: '42703', message: 'column invoices.deleted_at does not exist' }); // like the real one
    const all = (demo.answers[table] ?? (owner ? demo.owner : tenantTables)[table] ?? []) as Rec[], found = all.filter((r) => (owner ? OWNER : FILTERS).every((k) => q[k] === undefined || keep(r, k, q[k])));
    if (method === 'HEAD') return answer(200, undefined, found.length);
    if (accept.includes('vnd.pgrst.object')) return found.length ? answer(200, found[0]) : answer(406, { message: 'no rows', code: 'PGRST116', details: '0 rows' });
    return answer(200, found);
  }
  const path = p.split('/functions/v1/api/v1')[1];
  if (path === undefined) return answer(200, {}); // a signed upload address
  if (method !== 'GET') { const b = init.body; demo.sent.push({ method, path: path + url.search, body: typeof b === 'string' ? JSON.parse(b) : b }); }
  const given = demo.answers[`${method} ${path}`] ?? demo.answers[path];
  if (given instanceof Response) return given.clone() as Response;
  if (given !== undefined) return answer(200, given);
  if (path === '/caretaker/login') { demo.caretaker = true; return answer(200, { refreshToken: 'sample' }); }
  if (demo.caretaker && path === '/me') return answer(200, { ...ownerApi('/me', q)!, role: 'CARETAKER', name: CARETAKER.name, phone: CARETAKER.phone });
  const key = q.key ?? '';
  if (key.startsWith('room/')) return answer(200, { url: roomPicture(key) });
  if (demo.who === 'owner' && path === '/caretaker/home') return answer(200, caretakerHome(demo.owner));
  if (demo.who === 'owner' && path.startsWith('/caretakers')) return answer(200, caretakersApi(demo.owner, method, path, demo.sent.at(-1)?.body as Rec));
  if (method === 'GET' && demo.who === 'owner' && (/\/(pdf|receipt|settlement)$/.test(path) || q.format)) return answer(409, { code: 'SAMPLE_REFUSED', message: 'This is the demo. On your own account the file opens here.' });
  if (method === 'GET' && path === '/meters/stickers') return answer(409, { code: 'SAMPLE_REFUSED', message: 'This is the demo. On your own account the sticker PDF opens here.' });
  if (method !== 'GET' && demo.who === 'owner') {
    try {
      const b = demo.sent[demo.sent.length - 1].body as Rec;
      if (path === '/caretaker/payments') return answer(201, caretakerCash(demo.owner, b));
      if (path === '/caretaker/meter-readings') return answer(201, ownerSave(demo.owner, method, '/meter-readings', { ...b, readOn: today(), rate: demo.owner.org_settings[0].electricity_rate ?? 8.5, bill: true })!);
      const saved = ownerSave(demo.owner, method, path.replace('/caretaker/', '/'), b);
      if (saved) return answer(200, saved);
    } catch (e) { return answer(409, { code: 'SAMPLE_REFUSED', message: (e as Error).message }); }
  }
  if (method === 'POST' && path === '/files/upload-url') return answer(200, { url: 'https://files.test/upload', key: 'sample/' + demo.sent.length + (String((demo.sent.at(-1)?.body as any)?.contentType).startsWith('audio/') ? '.webm' : '') });
  const sentBody = demo.sent.at(-1)?.body as Rec | undefined;
  if (method === 'POST' && (path.endsWith('/advance-payments') || (path === '/payments' && sentBody?.advance))) {
    const i = demo.owner.invoices.find((x) => x.id === sentBody!.invoiceId), due = i ? i.total - i.amount_paid : 0;
    return answer(200, { id: 'pay-sample', type: 'ADVANCE', receiptNo: 'RCT/2026/0031', kept: Number(sentBody!.amount) - due, bills: i ? [{ no: i.invoice_no, amount: due }] : [] });
  }
  if (method === 'POST' && (path === '/payments' || path.endsWith('/deposit-payments') || path.endsWith('/approve'))) return answer(200, { id: 'pay-sample', receiptNo: 'RCT/2026/0031' });
  if (method === 'POST' && path === '/speech/text') return answer(200, { text: 'The bathroom tap is leaking since morning.' });
  return answer(200, (demo.who === 'owner' ? ownerApi(path, q) : demo.who === 'ops' ? opsApi(path, q) : tenantApi()[path]) ?? {});
}
