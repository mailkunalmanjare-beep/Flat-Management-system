// The colours and sizes of every app: green with a little gold (ADR-056).
import { Platform, useWindowDimensions, type ViewStyle } from 'react-native';

export const C = {
  primary: '#12713F', primaryDark: '#0B4F2C', link: '#0F6638', primarySoft: '#E5F4EA', primaryMuted: '#B4DFC2', primaryMid: '#62B784', primaryTint: '#EAF7EE',
  /** One small spot per screen: the thing to notice. */
  gold: '#F4BC45', goldSoft: '#FFF3D3',
  navy: '#0E3B28', navyLine: '#1F5540', navyMuted: '#C3DBCD', background: '#E3EAE3', frame: '#F1F5EF', surface: '#FFFFFF', surfaceAlt: '#F1F5EF', chip: '#ECF1EB',
  text: '#13201A', textSecondary: '#526058', textLabel: '#33413A', textMuted: '#5B6961', border: '#E2E9E1', inputBorder: '#D8E1D8', field: '#F8FBF8', fieldBorder: '#C6D3C9', fieldError: '#FFF7F7', divider: '#EAF0E9', hatch: '#CBD5CC',
  success: '#1E7A4C', successSoft: '#E1F3E8', warning: '#8A5A0B', warningSoft: '#FFF1DA', danger: '#B42828', dangerSoft: '#FBE7E7', neutral: '#48564E', neutralSoft: '#ECF1EB', info: '#1F5C8C', infoSoft: '#E4F0F9', peach: '#FDECE0',
};
export const R = { frame: 32, panel: 28, xl: 24, card: 22, lg: 20, md: 14, sm: 12 };
export const shadow = { raised: '0 14px 30px rgba(14,90,52,0.26)', button: '0 6px 16px rgba(14,90,52,0.26)', menu: '0 10px 30px rgba(14,40,26,0.18)' };
/** The one strong card of a page. */
const green = 'linear-gradient(135deg, #167A45 0%, #0E5C35 55%, #0A4527 100%)';
export const FONT = { 400: 'Poppins', 500: 'PoppinsMedium', 600: 'PoppinsSemiBold' } as const;
export type Weight = keyof typeof FONT;
export const isWeb = Platform.OS === 'web';
export const heroBg = { backgroundColor: C.primary, ...(isWeb ? { backgroundImage: green } : { experimental_backgroundImage: green }) } as ViewStyle;
/** Shown until the owner's own brand is known. The websites keep their name; the Android app is roomsOne (ADR-045). */
export const productName = isWeb ? 'FlatDesk' : 'roomsOne';

export type Tone = 'success' | 'warning' | 'danger' | 'neutral' | 'primary' | 'info';
export const tone: Record<Tone, [fg: string, bg: string]> = {
  success: [C.success, C.successSoft], warning: [C.warning, C.warningSoft], danger: [C.danger, C.dangerSoft], neutral: [C.neutral, C.neutralSoft], primary: [C.primaryDark, C.primarySoft],
  /** On its way: not the green of "done". */
  info: [C.info, C.infoSoft],
};

/** The phone layout: narrow windows and a phone held sideways. */
export function usePhone() { const s = useWindowDimensions(); return s.width < 700 || s.height < 500; }
export const shadowed = (s: string): ViewStyle => ({ boxShadow: s });
