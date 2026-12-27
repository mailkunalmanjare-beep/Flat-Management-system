export type Picked = { name: string; bytes: Uint8Array; uri?: string };
export type CheckoutOptions = { keyId: string; orderId: string; amountPaise: number; name: string; description: string; email?: string | null; phone?: string | null; method?: string | null; image?: string | null };
export type CheckoutResult = { orderId: string; paymentId: string; signature: string };
export const MIME: Record<string, string> = { pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webm: 'audio/webm', m4a: 'audio/mp4', ogg: 'audio/ogg', mp3: 'audio/mpeg', xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' };
/** Words of the phone's file chooser; changed with the language (core/lang.ts). */
export const mimeOf = (name: string) => MIME[name.toLowerCase().split('.').pop()!] ?? 'application/octet-stream';
export const words = { camera: 'Take a photo', gallery: 'Choose from gallery', file: 'Choose a file', noApp: 'No app on this phone can open this.', badPhoto: 'This photo cannot be opened. Take a new photo, or choose another one.', notOnPhone: 'This photo is not on your phone yet. Open it in your gallery first, then choose it again.', noMic: 'Recording does not work here. Use Chrome, or type instead.', micBlocked: 'Allow the microphone for this website, then try again.' };
/** Something the person can solve on their phone; its text is shown (core/errors.ts shows errors that have a code). */
export class DeviceError extends Error { code = 'DEVICE'; }
/** Recordings (P1-VOICE-01): a stored key ending like this is a voice note. */
export const isVoice = (key?: string | null) => /\.(webm|m4a|ogg|mp3)$/i.test(key ?? '');
export type Recorder = { stop: () => Promise<Picked>; cancel: () => void };
