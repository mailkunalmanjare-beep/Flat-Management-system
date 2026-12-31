// Ports of ui_kit/lib/src/web_io_browser.dart and resident_app/lib/razorpay_checkout.dart.
import { DeviceError, MIME, mimeOf, words, type CheckoutOptions, type CheckoutResult, type Picked, type Recorder } from './types';
export * from './types';

/** Starts the microphone; stop() gives the recording as the browser makes it (webm in Chrome, m4a in Safari). */
export async function startRecording(): Promise<Recorder> {
  if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === 'undefined') throw new DeviceError(words.noMic);
  const stream = await navigator.mediaDevices.getUserMedia({ audio: true }).catch(() => { throw new DeviceError(words.micBlocked); });
  const want = ['audio/webm', 'audio/mp4', 'audio/ogg'].find((x) => MediaRecorder.isTypeSupported(x));
  const rec = new MediaRecorder(stream, want ? { mimeType: want } : undefined), parts: Blob[] = [], end = () => stream.getTracks().forEach((x) => x.stop());
  rec.ondataavailable = (e) => { if (e.data.size) parts.push(e.data); };
  rec.start();
  return {
    stop: () => new Promise((done) => {
      rec.onstop = async () => {
        end();
        const type = (rec.mimeType || want || 'audio/webm').split(';')[0], ext = Object.entries(MIME).find(([, m]) => m === type)?.[0] ?? 'webm', b = new Blob(parts, { type });
        done({ name: 'voice.' + ext, bytes: new Uint8Array(await b.arrayBuffer()), uri: URL.createObjectURL(b) });
      };
      rec.stop();
    }),
    cancel: () => { rec.onstop = null; if (rec.state !== 'inactive') rec.stop(); end(); },
  };
}
function choose(accept: string, camera = false): Promise<File | null> {
  return new Promise((done) => {
    const i = document.createElement('input');
    i.type = 'file'; i.accept = accept; i.style.display = 'none'; i.setAttribute('data-testid', 'chooser');
    if (camera) i.setAttribute('capture', 'environment'); // phones open the back camera at once; computers ignore it
    const end = (f: File | null) => { i.remove(); done(f); };
    i.onchange = () => end(i.files?.[0] ?? null);
    i.addEventListener('cancel', () => end(null));
    document.querySelectorAll('[data-testid=chooser]').forEach((x) => x.remove());
    document.body.append(i); // phones may forget a chooser that is not in the page while the camera or gallery is open
    i.click();
  });
}
/** A photo that is only in the cloud (Google Photos, iCloud) cannot be read: say so instead of waiting for ever. */
const bytesOf = async (b: Blob) => new Uint8Array(await b.arrayBuffer().catch(() => { throw new DeviceError(words.notOnPhone); }));
export async function pickFile(accept: string, camera = false): Promise<Picked | null> {
  const f = await choose(accept, camera);
  return f && { name: f.name, bytes: await bytesOf(f) };
}
/** The picture for drawing. An <img> opens what the phone itself can show, also very large photos and an iPhone's HEIC in Safari. */
async function open(b: Blob): Promise<{ img: HTMLImageElement | ImageBitmap; w: number; h: number; end: () => void } | null> {
  const url = URL.createObjectURL(b), img = new Image(), end = () => URL.revokeObjectURL(url);
  if (await new Promise((ok) => { img.onload = () => ok(true); img.onerror = () => ok(false); img.src = url; })) return { img, w: img.naturalWidth, h: img.naturalHeight, end };
  end();
  const m = await createImageBitmap(b).catch(() => null);
  return m && { img: m, w: m.width, h: m.height, end: () => m.close() };
}
/** The picture with its longest side at most `max`, or null when this browser cannot open it. */
async function resize(b: Blob, max: number, png = false): Promise<Blob | null> {
  const p = await open(b);
  if (!p) return null;
  try {
    const k = Math.min(1, max / Math.max(p.w, p.h)), c = document.createElement('canvas');
    c.width = Math.round(p.w * k); c.height = Math.round(p.h * k);
    const g = c.getContext('2d')!, save = (type: string) => new Promise<Blob | null>((done) => c.toBlob(done, type, 0.8));
    g.drawImage(p.img, 0, 0, c.width, c.height);
    const asPng = png ? await save('image/png') : null;
    if (asPng && asPng.size < 4.5e6) return asPng; // the server takes 5 MB
    g.globalCompositeOperation = 'destination-over'; g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); // a JPEG has no see-through parts: white, not black
    return await save('image/jpeg');
  } finally { p.end(); }
}
/** A chosen JPG or PNG made small enough to send; PDFs and small pictures stay as they are. */
export async function smaller(f: Picked): Promise<Picked> {
  if (!/\.(jpe?g|png)$/i.test(f.name) || f.bytes.length < 1e6) return f;
  const b = await resize(new Blob([f.bytes as any], { type: mimeOf(f.name) }), 2000);
  return b && b.size < f.bytes.length ? { name: f.name.replace(/\.\w+$/, '.jpg'), bytes: await bytesOf(b) } : f;
}
/** A photo from the camera (`camera`) or the saved ones, made small enough to send quickly from a basement. `uri` shows it. With `png` a PNG stays one. */
export async function pickPhoto(camera: boolean, png = false): Promise<Picked | null> {
  const f = await choose('image/*', camera);
  if (!f) return null;
  const small = await resize(f, 1800, png && /\.png$/i.test(f.name)), known = /^image\/(jpeg|png)$/.test(f.type) && f.size < 4.5e6 ? f : null, b = small ?? known; // cannot be opened here but the server knows it: send it as it is
  if (!b) { await bytesOf(f.slice(0, 1)); throw new DeviceError(words.badPhoto); }
  return { name: b.type === 'image/png' ? 'photo.png' : 'photo.jpg', bytes: await bytesOf(b), uri: URL.createObjectURL(b) };
}
/** True on phones and tablets: a tel: link opens the dialer there, and usually does nothing on a computer. */
export const canCall = () => /Android|iPhone|iPod/i.test(navigator.userAgent);
/** `sameTab` for tel: links, so no empty tab stays behind. */
export function openUrl(url: string, sameTab = false) { if (sameTab) window.location.href = url; else window.open(url, '_blank', 'noopener'); }

export async function saveBytes(name: string, bytes: Uint8Array, mime: string, open = false) {
  const url = URL.createObjectURL(new Blob([bytes as any], { type: mime }));
  // also a download when the browser blocks the new tab
  if (!open || !window.open(url, '_blank')) { const a = document.createElement('a'); a.href = url; a.download = name; a.click(); }
  setTimeout(() => URL.revokeObjectURL(url), 60000);
}
/** The text in the QR code of a photo, or null. Tried at several sizes: Aadhaar codes are dense. */
export async function readQr(file: Picked): Promise<string | null> {
  const { default: jsQR } = await import('jsqr');
  const img = await createImageBitmap(new Blob([file.bytes as any])).catch(() => null);
  if (!img) return null;
  for (const max of [1600, 2400, 1000, 700]) {
    const k = Math.min(1, max / Math.max(img.width, img.height)), c = document.createElement('canvas');
    c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
    const g = c.getContext('2d', { willReadFrequently: true })!;
    g.drawImage(img, 0, 0, c.width, c.height);
    const r = jsQR(g.getImageData(0, 0, c.width, c.height).data, c.width, c.height);
    if (r?.data) return r.data;
  }
  return null;
}
export const canCheckout = true;
const script = () => new Promise<any>((ok, no) => {
  const w = window as any;
  if (w.Razorpay) return ok(w.Razorpay);
  const s = document.createElement('script');
  s.src = 'https://checkout.razorpay.com/v1/checkout.js'; s.onload = () => ok(w.Razorpay); s.onerror = () => no(new Error('Failed to fetch'));
  document.head.appendChild(s);
});
/** UPI, card or net banking for an order our server created; null when closed without paying. */
export async function openCheckout(o: CheckoutOptions): Promise<CheckoutResult | null> {
  const Razorpay = await script();
  return new Promise((done) => new Razorpay({
    key: o.keyId, order_id: o.orderId, amount: o.amountPaise, currency: 'INR', name: o.name, description: o.description, image: o.image ?? undefined,
    prefill: { email: o.email ?? undefined, contact: o.phone ?? undefined, method: o.method ?? undefined }, theme: { color: '#12713F' },
    handler: (r: any) => done({ orderId: r.razorpay_order_id ?? '', paymentId: r.razorpay_payment_id ?? '', signature: r.razorpay_signature ?? '' }),
    modal: { ondismiss: () => done(null) },
  }).open());
}
