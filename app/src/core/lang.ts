// The language of the screens (P1-I18N-01), shared by the owner and tenant apps. Each app keeps its own texts in l10n/.
import { words } from '../device/types';
import { errorWords } from './errors';
import { prefs } from './prefs';
import { Store } from './store';

export type Lang = 'en' | 'hi' | 'mr';
export const LANGUAGES: { value: Lang; label: string }[] = [{ value: 'en', label: 'English' }, { value: 'hi', label: 'हिन्दी' }, { value: 'mr', label: 'मराठी' }];
const isLang = (v: unknown): v is Lang => LANGUAGES.some((l) => l.value === v);
/** Words of the shared parts (dialogs, menus, dates), of errors and of the phone's file chooser. */
const SHARED = {
  en: {
    ui: { retry: 'Retry', signOut: 'Sign out', close: 'Close', cancel: 'Cancel', save: 'Save', messages: 'Messages', notifications: 'Notifications', unread: 'Notifications, unread', back: 'Back', clear: 'Clear', menu: 'Menu', general: 'GENERAL', more: 'More', prevMonth: 'Previous month', nextMonth: 'Next month', collected: 'Collected this month', showPassword: 'Show password', hidePassword: 'Hide password' },
    error: { ...errorWords }, file: { ...words },
  },
  hi: {
    ui: { retry: 'फिर कोशिश करें', signOut: 'लॉगआउट', close: 'बंद करें', cancel: 'रद्द करें', save: 'सेव करें', messages: 'संदेश', notifications: 'सूचनाएँ', unread: 'सूचनाएँ, नई', back: 'पीछे', clear: 'मिटाएँ', menu: 'मेन्यू', general: 'और', more: 'और', prevMonth: 'पिछला महीना', nextMonth: 'अगला महीना', collected: 'इस महीने मिला', showPassword: 'पासवर्ड दिखाएँ', hidePassword: 'पासवर्ड छिपाएँ' },
    error: { offline: 'इंटरनेट कनेक्शन नहीं है। जाँचें और फिर से कोशिश करें।', generic: 'कुछ गलत हो गया। कृपया फिर से कोशिश करें।' },
    file: { camera: 'फ़ोटो लें', gallery: 'गैलरी से चुनें', file: 'फ़ाइल चुनें', noApp: 'इसे खोलने के लिए फ़ोन में कोई ऐप नहीं है।', badPhoto: 'यह फ़ोटो नहीं खुल रही। नई फ़ोटो लें या दूसरी चुनें।', notOnPhone: 'यह फ़ोटो अभी आपके फ़ोन में नहीं है। पहले गैलरी में खोलें, फिर दोबारा चुनें।', noMic: 'यहाँ रिकॉर्डिंग नहीं चलती। Chrome में खोलें, या लिखें।', micBlocked: 'इस वेबसाइट को माइक चलाने की अनुमति दें, फिर कोशिश करें।' },
  },
  mr: {
    ui: { retry: 'पुन्हा प्रयत्न करा', signOut: 'लॉगआउट', close: 'बंद करा', cancel: 'रद्द करा', save: 'सेव्ह करा', messages: 'संदेश', notifications: 'सूचना', unread: 'सूचना, नवीन', back: 'मागे', clear: 'पुसा', menu: 'मेनू', general: 'आणखी', more: 'आणखी', prevMonth: 'मागचा महिना', nextMonth: 'पुढचा महिना', collected: 'या महिन्यात मिळाले', showPassword: 'पासवर्ड दाखवा', hidePassword: 'पासवर्ड लपवा' },
    error: { offline: 'इंटरनेट कनेक्शन नाही. तपासा आणि पुन्हा प्रयत्न करा.', generic: 'काहीतरी चुकले. कृपया पुन्हा प्रयत्न करा.' },
    file: { camera: 'फोटो काढा', gallery: 'गॅलरीतून निवडा', file: 'फाइल निवडा', noApp: 'हे उघडण्यासाठी फोनमध्ये कोणतेही ॲप नाही.', badPhoto: 'हा फोटो उघडत नाही. नवीन फोटो काढा किंवा दुसरा निवडा.', notOnPhone: 'हा फोटो अजून तुमच्या फोनमध्ये नाही. आधी गॅलरीत उघडा, मग पुन्हा निवडा.', noMic: 'येथे रेकॉर्डिंग चालत नाही. Chrome मध्ये उघडा, किंवा लिहा.', micBlocked: 'या वेबसाइटला माइक वापरण्याची परवानगी द्या, मग पुन्हा प्रयत्न करा.' },
  },
};
export const uiWords = { ...SHARED.en.ui };
class Language extends Store {
  code: Lang = 'en';
  set(code: Lang, save = true) {
    this.code = code;
    const w = SHARED[code];
    Object.assign(uiWords, w.ui); Object.assign(errorWords, w.error); Object.assign(words, w.file);
    if (save) void prefs.set('locale', code);
    this.changed();
  }
  /** The saved language, else the phone's or browser's own. */
  async init() {
    const saved = await prefs.get('locale'), own = Intl.DateTimeFormat().resolvedOptions().locale?.slice(0, 2);
    this.set(isLang(saved) ? saved : isLang(own) ? own : 'en', false);
  }
}
export const lang = new Language();
