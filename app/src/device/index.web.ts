// Ports of ui_kit/lib/src/web_io_browser.dart and resident_app/lib/razorpay_checkout.dart.
import { type CheckoutOptions, type CheckoutResult, type Picked } from './types';
export * from './types';

export function pickFile(accept: string): Promise<Picked | null> {
  return new Promise((done) => {
    const i = document.createElement('input');
    i.type = 'file'; i.accept = accept;
    i.onchange = async () => { const f = i.files?.[0]; done(f ? { name: f.name, bytes: new Uint8Array(await f.arrayBuffer()) } : null); };
    i.addEventListener('cancel', () => done(null));
    i.click();
  });
}
/** `sameTab` for tel: links, so no empty tab stays behind. */
export function openUrl(url: string, sameTab = false) { window.open(url, sameTab ? '_self' : '_blank', sameTab ? undefined : 'noopener'); }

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
