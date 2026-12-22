// Ports of ui_kit/lib/src/web_io_browser.dart and resident_app/lib/razorpay_checkout.dart.
import { MIME, words, type CheckoutOptions, type CheckoutResult, type Picked, type Recorder } from './types';
export * from './types';

/** Starts the microphone; stop() gives the recording as the browser makes it (webm in Chrome, m4a in Safari). */
export async function startRecording(): Promise<Recorder> {
  if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === 'undefined') throw new Error(words.noMic);
  const stream = await navigator.mediaDevices.getUserMedia({ audio: true }).catch(() => { throw new Error(words.micBlocked); });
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
export function pickFile(accept: string, camera = false): Promise<Picked | null> {
  return new Promise((done) => {
    const i = document.createElement('input');
    i.type = 'file'; i.accept = accept;
    if (camera) i.setAttribute('capture', 'environment'); // phones open the back camera at once; computers ignore it
    i.onchange = async () => { const f = i.files?.[0]; done(f ? { name: f.name, bytes: new Uint8Array(await f.arrayBuffer()) } : null); };
    i.addEventListener('cancel', () => done(null));
    i.click();
  });
}
/** A photo from the camera (`camera`) or the saved ones, made small enough to send quickly from a basement. `uri` shows it. With `png` a PNG stays one. */
export async function pickPhoto(camera: boolean, png = false): Promise<Picked | null> {
  const f = await pickFile('image/*', camera);
  if (!f) return null;
  const img = await createImageBitmap(new Blob([f.bytes as any])).catch(() => null);
  if (!img) throw new Error(words.badPhoto);
  const k = Math.min(1, 2000 / Math.max(img.width, img.height)), c = document.createElement('canvas');
  c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
  const g = c.getContext('2d')!, save = (type: string) => new Promise<Blob | null>((done) => c.toBlob(done, type, 0.85));
  g.drawImage(img, 0, 0, c.width, c.height);
  const asPng = png && /\.png$/i.test(f.name) ? await save('image/png') : null, keep = !!asPng && asPng.size < 4.5e6; // the server takes 5 MB
  if (!keep) { g.globalCompositeOperation = 'destination-over'; g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); } // a JPEG has no see-through parts: white, not black
  const small = keep ? asPng : await save('image/jpeg');
  if (!small) throw new Error(words.badPhoto);
  return { name: keep ? 'photo.png' : 'photo.jpg', bytes: new Uint8Array(await small.arrayBuffer()), uri: URL.createObjectURL(small) };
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
    prefill: { email: o.email ?? undefined, contact: o.phone ?? undefined, method: o.method ?? undefined }, theme: { color: '#3D7BF7' },
    handler: (r: any) => done({ orderId: r.razorpay_order_id ?? '', paymentId: r.razorpay_payment_id ?? '', signature: r.razorpay_signature ?? '' }),
    modal: { ondismiss: () => done(null) },
  }).open());
}
