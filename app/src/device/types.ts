export type Picked = { name: string; bytes: Uint8Array; uri?: string };
export type CheckoutOptions = { keyId: string; orderId: string; amountPaise: number; name: string; description: string; email?: string | null; phone?: string | null; method?: string | null; image?: string | null };
export type CheckoutResult = { orderId: string; paymentId: string; signature: string };
export const MIME: Record<string, string> = { pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webm: 'audio/webm', m4a: 'audio/mp4', ogg: 'audio/ogg', mp3: 'audio/mpeg', xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' };
/** Words of the phone's file chooser; the tenant app changes them with the language. */
export const mimeOf = (name: string) => MIME[name.toLowerCase().split('.').pop()!] ?? 'application/octet-stream';
export const words = { camera: 'Take a photo', gallery: 'Choose from gallery', file: 'Choose a file', noApp: 'No app on this phone can open this.', badPhoto: 'This file is not a photo. Take the photo again.', noMic: 'Recording does not work here. Use Chrome, or type instead.', micBlocked: 'Allow the microphone for this website, then try again.' };
/** Recordings (P1-VOICE-01): a stored key ending like this is a voice note. */
export const isVoice = (key?: string | null) => /\.(webm|m4a|ogg|mp3)$/i.test(key ?? '');
export type Recorder = { stop: () => Promise<Picked>; cancel: () => void };
