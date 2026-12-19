import AsyncStorage from '@react-native-async-storage/async-storage';

/** Small settings kept on this phone or in this browser. */
export const prefs = {
  get: (k: string) => AsyncStorage.getItem(k).catch(() => null),
  set: (k: string, v: string | null) => (v === null ? AsyncStorage.removeItem(k) : AsyncStorage.setItem(k, v)).catch(() => {}),
};
