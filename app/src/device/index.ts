// Port of mobile_app/lib/phone_io.dart: camera, gallery, files, links and PDFs on the phone. Websites use index.web.ts.
import { scanFromURLAsync } from 'expo-camera';
import * as DocumentPicker from 'expo-document-picker';
import { File, Paths } from 'expo-file-system';
import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';
import { startActivityAsync } from 'expo-intent-launcher';
import * as Linking from 'expo-linking';
import { shareAsync } from 'expo-sharing';
import { safeFileName } from '../core/format';
import { sheet, toast } from '../ui/overlay';
import { DeviceError, MIME, words, type CheckoutOptions, type CheckoutResult, type Picked } from './types';
export * from './types';

const MAX = 2400; // readable on an A4 print and far below the 5 MB limit
const read = async (uri: string) => new Uint8Array(await new File(uri).arrayBuffer());
function write(name: string, bytes: Uint8Array) { const f = new File(Paths.cache, safeFileName(name)); if (f.exists) f.delete(); f.write(bytes); return f; }

/** `accept` like ".pdf,.jpg,.png"; null when the person closed the chooser. */
/** ponytail: phones record only in the website for now; the Android app waits (CLAUDE.md). */
export async function startRecording(): Promise<import('./types').Recorder> { throw new DeviceError(words.noMic); }
export async function pickFile(accept: string): Promise<Picked | null> {
  const ext = accept.split(',').map((e) => e.trim().replace('.', ''));
  const choices = [{ value: 'camera', icon: 'photo_camera_outlined', label: words.camera }, { value: 'gallery', icon: 'photo_library_outlined', label: words.gallery }];
  if (ext.includes('pdf')) choices.push({ value: 'file', icon: 'upload_file', label: words.file });
  const from = ext.includes('jpg') ? await sheet(choices) : 'file';
  if (!from) return null;
  if (from === 'file') {
    const r = await DocumentPicker.getDocumentAsync({ type: [...new Set(ext.map((e) => MIME[e]).filter(Boolean))], copyToCacheDirectory: true });
    if (r.canceled) return null;
    return { name: r.assets[0].name, uri: r.assets[0].uri, bytes: await read(r.assets[0].uri) };
  }
  return photo(from === 'camera');
}
/** A photo from the camera or the gallery, as a JPEG small enough to send. `uri` shows it. With `png` a PNG stays one. */
export const pickPhoto = (camera: boolean, png = false): Promise<Picked | null> => photo(camera, png);
/** Photos from the camera and gallery are already small here. */
export const smaller = async (f: Picked) => f;
export const canCall = () => true;
async function photo(camera: boolean, png = false): Promise<Picked | null> {
  if (camera && !(await ImagePicker.requestCameraPermissionsAsync()).granted) return null;
  const r = await (camera ? ImagePicker.launchCameraAsync : ImagePicker.launchImageLibraryAsync)({ mediaTypes: ['images'], quality: 1 });
  if (r.canceled) return null;
  const a = r.assets[0], ctx = ImageManipulator.manipulate(a.uri);
  if (Math.max(a.width, a.height) > MAX) ctx.resize(a.width >= a.height ? { width: MAX } : { height: MAX });
  const image = await ctx.renderAsync(), name = (a.fileName ?? 'photo.jpg').replace(/\.\w+$/, '');
  if (png && a.mimeType === 'image/png') {
    const out = await image.saveAsync({ format: SaveFormat.PNG }), bytes = await read(out.uri);
    if (bytes.length < 4.5e6) return { name: name + '.png', uri: out.uri, bytes }; // the server takes 5 MB
  }
  const out = await image.saveAsync({ compress: 0.85, format: SaveFormat.JPEG });
  return { name: name + '.jpg', uri: out.uri, bytes: await read(out.uri) };
}

/** Phone, WhatsApp and UPI links open their app; everything else the browser. */
export function openUrl(url: string, _sameTab = false) { Linking.openURL(url).catch(() => toast(words.noApp)); }

/** PDFs open in the phone's viewer (`open`); other files go to the share sheet (save, WhatsApp, e-mail). */
export async function saveBytes(name: string, bytes: Uint8Array, mime: string, open = false) {
  const f = write(name, bytes);
  if (open) {
    try { await startActivityAsync('android.intent.action.VIEW', { data: f.contentUri, type: mime, flags: 1 }); return; } catch { /* no PDF app: share it instead */ }
  }
  await shareAsync(f.uri, { mimeType: mime }).catch(() => toast(words.noApp));
}
/** The text in the QR code of a photo, or null. */
export async function readQr(file: Picked): Promise<string | null> {
  return (await scanFromURLAsync(file.uri ?? write('qr.jpg', file.bytes).uri, ['qr']).catch(() => []))[0]?.data ?? null;
}
/** Razorpay's checkout is a browser script; the Android app pays by UPI with a screenshot (ADR-037). */
export const canCheckout = false;
export async function openCheckout(_: CheckoutOptions): Promise<CheckoutResult | null> { return null; }
