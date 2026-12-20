export type Picked = { name: string; bytes: Uint8Array; uri?: string };
export type CheckoutOptions = { keyId: string; orderId: string; amountPaise: number; name: string; description: string; email?: string | null; phone?: string | null; method?: string | null; image?: string | null };
export type CheckoutResult = { orderId: string; paymentId: string; signature: string };
export const MIME: Record<string, string> = { pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' };
/** Words of the phone's file chooser; the tenant app changes them with the language. */
export const mimeOf = (name: string) => MIME[name.toLowerCase().split('.').pop()!] ?? 'application/octet-stream';
export const words = { camera: 'Take a photo', gallery: 'Choose from gallery', file: 'Choose a file', noApp: 'No app on this phone can open this.', badPhoto: 'This file is not a photo. Take the photo again.' };
