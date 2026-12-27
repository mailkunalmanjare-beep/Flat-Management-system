import { resetDemo, sampleFetch } from '../src/demo/server';
jest.mock('@react-native-async-storage/async-storage', () => require('@react-native-async-storage/async-storage/jest/async-storage-mock'));
jest.mock('../src/core/live', () => ({ watch: () => () => {}, useLive: () => {} }));
jest.mock('expo-clipboard', () => ({ setStringAsync: jest.fn(async () => true) }));
jest.mock('../src/device', () => ({
  ...jest.requireActual('../src/device/types'), pickFile: jest.fn(async () => ({ name: 'photo.jpg', bytes: new Uint8Array([1, 2, 3]) })), smaller: jest.fn(async (f) => f), startRecording: jest.fn(async () => ({ stop: async () => ({ name: 'voice.webm', bytes: new Uint8Array([26, 69]), uri: 'blob:voice' }), cancel: () => {} })), pickPhoto: jest.fn(async () => ({ name: 'photo.jpg', bytes: new Uint8Array([1, 2, 3]), uri: 'photo.jpg' })), canCall: jest.fn(() => true), openUrl: jest.fn(), saveBytes: jest.fn(), readQr: jest.fn(async () => 'qr'), canCheckout: false, openCheckout: jest.fn(),
}));
(globalThis as any).fetch = sampleFetch;
beforeEach(() => void resetDemo());
// the stand-in views never answer where they are on the screen, so no menu would open
jest.requireActual('@react-native/jest-preset/jest/MockNativeMethods').default.measureInWindow.mockImplementation((on: (...at: number[]) => void) => on(0, 0, 100, 40));
