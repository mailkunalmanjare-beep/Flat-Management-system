// Port of core/lib/src/{api_client,api_failure}.dart: the Edge Function `api` with the Supabase login.
import { safeFileName } from './format';

/** Error from the server in its one shape {code, message, field, traceId}. */
export class ApiFailure extends Error {
  constructor(readonly code: string, message: string, readonly field?: string | null, readonly traceId?: string | null) { super(message); }
}
export type Auth = { get(): Promise<string | null>; refresh(): Promise<string | null> };
type Query = Record<string, string | number | boolean | null | undefined>;
type Json = Record<string, any>;
const offline = () => new ApiFailure('NETWORK', 'Could not reach the server. Check your connection and try again.');

export class ApiClient {
  constructor(private base: string, private auth: Auth, private fetcher: typeof fetch = (...a) => fetch(...a)) {}

  get = (path: string, query?: Query) => this.json('GET', path, undefined, query);
  /** `key`: the same key twice records one payment. */
  post = (path: string, body: unknown = {}, key?: string) => this.json('POST', path, body, undefined, key);
  put = (path: string, body: unknown = {}) => this.json('PUT', path, body);
  delete = (path: string) => this.json('DELETE', path);
  getList = async (path: string, query?: Query) => (await this.get(path, query)) as unknown as Json[];
  getBytes = async (path: string, query?: Query) => new Uint8Array(await (await this.send('GET', path, undefined, {}, query)).arrayBuffer());

  /** Multipart upload of one file under the form field `file`. */
  async postFile(path: string, name: string, bytes: Uint8Array): Promise<Json> {
    const b = 'roomsone' + Math.random().toString(36).slice(2), enc = new TextEncoder();
    const head = enc.encode(`--${b}\r\nContent-Disposition: form-data; name="file"; filename="${safeFileName(name).replace(/[\r\n]/g, '_')}"\r\nContent-Type: application/octet-stream\r\n\r\n`), tail = enc.encode(`\r\n--${b}--\r\n`);
    const body = new Uint8Array(head.length + bytes.length + tail.length);
    body.set(head); body.set(bytes, head.length); body.set(tail, head.length + bytes.length);
    return this.parse(await this.send('POST', path, body, { 'Content-Type': `multipart/form-data; boundary=${b}` }));
  }

  /** Upload with a signed URL from POST /files/upload-url (no login sent: the URL is the permission). */
  async putToStorage(url: string, bytes: Uint8Array, contentType: string) {
    const put = () => this.fetcher(url, { method: 'PUT', headers: { 'Content-Type': contentType }, body: bytes as any });
    const r = await put().catch(put).catch(() => { throw offline(); }); // a weak connection gets a second try
    if (!r.ok) throw new ApiFailure('UPLOAD', 'The file could not be uploaded. Try again.');
  }

  private async json(method: string, path: string, body?: unknown, query?: Query, key?: string): Promise<Json> {
    const h: Record<string, string> = {};
    if (body !== undefined) h['Content-Type'] = 'application/json';
    if (key) h['Idempotency-Key'] = key;
    return this.parse(await this.send(method, path, body === undefined ? undefined : JSON.stringify(body), h, query));
  }
  private async parse(r: Response): Promise<Json> { const t = r.status === 204 ? '' : await r.text(); return t ? JSON.parse(t) : {}; }

  private async send(method: string, path: string, body: any, headers: Record<string, string>, query?: Query): Promise<Response> {
    const q = Object.entries(query ?? {}).filter(([, v]) => v != null && v !== '').map(([k, v]) => `${k}=${encodeURIComponent(String(v))}`).join('&');
    const url = this.base + path + (q ? '?' + q : '');
    const go = (token: string | null) => this.fetcher(url, { method, body, headers: token ? { ...headers, Authorization: 'Bearer ' + token } : headers });
    let r: Response;
    try {
      const token = await this.auth.get();
      r = await go(token);
      if (r.status === 401 && token) { const fresh = await this.auth.refresh().catch(() => null); if (fresh) r = await go(fresh); }
    } catch { throw offline(); }
    if (r.ok) return r;
    const e = await r.json().catch(() => null);
    throw typeof e?.code === 'string' ? new ApiFailure(e.code, e.message ?? '', e.field, e.traceId) : offline();
  }
}
