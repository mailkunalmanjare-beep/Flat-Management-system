// Port of ui_kit/lib/src/theme.dart ("Comet" design, ADR-029).
import { Platform, useWindowDimensions, type ViewStyle } from 'react-native';

export const C = {
  primary: '#1F6FEB', primaryDark: '#1450B8', link: '#1A5FD6', primarySoft: '#EAF3FF', primaryMuted: '#A6D2FF', primaryMid: '#6DB3FF', primaryTint: '#EEF5FF',
  navy: '#1E2738', navyLine: '#2B3A55', navyMuted: '#C3CAD8', background: '#E9E8EC', frame: '#F6F6F8', surface: '#FFFFFF', surfaceAlt: '#F6F6F8', chip: '#F3F2F5',
  text: '#16181D', textSecondary: '#5E6270', textLabel: '#3B3F4A', textMuted: '#6A6E7B', border: '#ECEBEF', inputBorder: '#E3E2E7', field: '#F8FAFD', fieldBorder: '#CDD5E1', fieldError: '#FFF7F7', divider: '#F0EFF3', hatch: '#D4D3D9',
  success: '#1E7A4C', successSoft: '#E3F3EA', warning: '#8A5A0B', warningSoft: '#FFF1DA', danger: '#B42828', dangerSoft: '#FBE7E7', neutral: '#4F5360', neutralSoft: '#F0EFF3',
};
export const R = { frame: 32, panel: 28, xl: 24, card: 22, lg: 20, md: 14, sm: 12 };
export const shadow = { raised: '0 14px 30px rgba(31,111,235,0.28)', button: '0 6px 16px rgba(31,111,235,0.28)', menu: '0 10px 30px rgba(20,30,50,0.18)' };
export const FONT = { 400: 'Poppins', 500: 'PoppinsMedium', 600: 'PoppinsSemiBold' } as const;
export type Weight = keyof typeof FONT;
export const isWeb = Platform.OS === 'web';
/** Shown until the owner's own brand is known. The websites keep their name; the Android app is roomsOne (ADR-045). */
export const productName = isWeb ? 'FlatDesk' : 'roomsOne';

export type Tone = 'success' | 'warning' | 'danger' | 'neutral' | 'primary';
export const tone: Record<Tone, [fg: string, bg: string]> = {
  success: [C.success, C.successSoft], warning: [C.warning, C.warningSoft], danger: [C.danger, C.dangerSoft], neutral: [C.neutral, C.neutralSoft], primary: [C.primaryDark, C.primarySoft],
};

/** The phone layout: narrow windows and a phone held sideways. */
export function usePhone() { const s = useWindowDimensions(); return s.width < 700 || s.height < 500; }
export const shadowed = (s: string): ViewStyle => ({ boxShadow: s });
