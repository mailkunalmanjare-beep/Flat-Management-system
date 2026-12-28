// Port of ui_kit/lib/src/line_icon.dart, plus Material icons under the names the Flutter screens use.
import createIconSet from '@expo/vector-icons/createIconSet';
import React from 'react';
import Svg, { Path } from 'react-native-svg';
import glyphs from '../../assets/icons.json';
import { C } from './theme';

/** Only the Material icons the screens use: 11 KB instead of 175 KB. A new icon: python scripts/make-fonts.py */
const MaterialIcons = createIconSet(glyphs, 'material', require('../../assets/icons.ttf'));

/** Icon paths from the design files (24×24). */
export const D = {
  house: 'M3 11l9-7 9 7M5 10v10h14V10M10 20v-6h4v6',
  dashboard: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',
  properties: 'M4 21V5l8-2v18M12 8l8 2v11M3 21h18',
  building: 'M4 21V5l8-2v18M12 8l8 2v11M3 21h18M7 8h2M7 12h2M7 16h2M15 13h2M15 17h2',
  flats: 'M3 21h18M5 21V7h14v14M9 11h2M13 11h2M9 15h2M13 15h2',
  occupants: 'M9 11.5a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM3 20c0-3.3 2.7-6 6-6s6 2.7 6 6M16 4.5a3.5 3.5 0 010 7M21 20c0-2.6-1.6-4.8-4-5.6',
  person: 'M9 11.5a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM3 20c0-3.3 2.7-6 6-6s6 2.7 6 6',
  invoices: 'M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6',
  payments: 'M3 6h18v13H3zM3 10h18M7 15h3',
  expenses: 'M12 3v18M17 7H9.5a2.5 2.5 0 000 5h5a2.5 2.5 0 010 5H6',
  complaints: 'M14.7 6.3a4 4 0 00-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 005.4-5.4l-2.5 2.5-2.4-.6-.6-2.4z',
  notices: 'M4 10v4h3l6 4V6L7 10zM17 9a4 4 0 010 6',
  reports: 'M4 20V10M10 20V4M16 20v-7M21 20H3',
  settings: 'M12 15a3 3 0 100-6 3 3 0 000 6zM12 2v3M12 19v3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M2 12h3M19 12h3M4.9 19.1L7 17M17 7l2.1-2.1',
  help: 'M12 21a9 9 0 100-18 9 9 0 000 18zM9.5 9.5a2.5 2.5 0 114 2c-.9.6-1.5 1.1-1.5 2.2M12 17h.01',
  logout: 'M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10',
  phone: 'M9 3h6a2 2 0 012 2v14a2 2 0 01-2 2H9a2 2 0 01-2-2V5a2 2 0 012-2zM11 18h2',
  search: 'M18 11a7 7 0 11-14 0 7 7 0 0114 0zM20 20l-3.5-3.5',
  mail: 'M5 5h14a2 2 0 012 2v10a2 2 0 01-2 2H5a2 2 0 01-2-2V7a2 2 0 012-2zM3 7l9 6 9-6',
  bell: 'M6 16V11a6 6 0 0112 0v5l2 2H4zM10 20a2 2 0 004 0',
  chevronDown: 'M6 9l6 6 6-6',
  chevronRight: 'M9 6l6 6-6 6',
  plus: 'M12 5v14M5 12h14',
  arrowUpRight: 'M7 17L17 7M8 7h9v9',
  refresh: 'M4 12a8 8 0 0114-5.3L20 9M20 4v5h-5',
  renew: 'M4 12a8 8 0 0114-5.3L20 9M20 4v5h-5M20 12a8 8 0 01-14 5.3L4 15M4 20v-5h5',
  water: 'M12 3s6 6.5 6 11a6 6 0 01-12 0c0-4.5 6-11 6-11z',
  bolt: 'M13 3L5 14h6l-1 7 8-11h-6z',
  lift: 'M8 3h8a2 2 0 012 2v14a2 2 0 01-2 2H8a2 2 0 01-2-2V5a2 2 0 012-2zM10 7h4',
  home: 'M4 20h16M6 20V9l6-5 6 5v11',
  check: 'M5 12l5 5 9-10',
  close: 'M6 6l12 12M18 6L6 18',
  upload: 'M12 16V4M7 9l5-5 5 5M4 20h16',
  download: 'M12 4v11M7 10l5 5 5-5M5 20h14',
  arrowUp: 'M12 19V5M5 12l7-7 7 7',
  file: 'M14 3H6v18h12V7zM14 3v4h4',
  attach: 'M21 12l-8.5 8.5a5 5 0 01-7-7L14 5a3.3 3.3 0 014.7 4.7L10 18.3a1.7 1.7 0 01-2.3-2.3L15 8.6',
  link: 'M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1',
  clock: 'M12 8v4l3 2M12 21a9 9 0 100-18 9 9 0 000 18z',
  warning: 'M12 8v5M12 16h.01M10.3 3.9L2 18a2 2 0 001.7 3h16.6a2 2 0 001.7-3L13.7 3.9a2 2 0 00-3.4 0z',
  chat: 'M4 5h16v11H8l-4 4z',
};

export function LineIcon({ d, size = 20, color = C.text, stroke = 1.7 }: { d: string; size?: number; color?: string; stroke?: number }) {
  return <Svg width={size} height={size} viewBox="0 0 24 24" aria-hidden><Path d={d} stroke={color} strokeWidth={stroke} strokeLinecap="round" strokeLinejoin="round" fill="none" /></Svg>;
}

/** Flutter's "edit_outlined" → the font's "edit", "mail_outline" → "mail-outline". */
const RENAMED: Record<string, string> = { copy: 'content-copy', door_front_door_outlined: 'door-front' };
export function iconName(n: string): string | null {
  const a = RENAMED[n] ?? n.replace(/_/g, '-'), b = a.replace(/-(outlined|rounded)$/, '');
  return [a, b + '-outline', b].find((x) => x in MaterialIcons.glyphMap) ?? null;
}
export const Ic = ({ n, size = 20, color = C.text }: { n: string; size?: number; color?: string }) => <MaterialIcons name={(iconName(n) ?? 'help-outline') as any} size={size} color={color} aria-hidden />;

export function GoogleLogo({ size = 18 }: { size?: number }) {
  return (
    <Svg width={size} height={size} viewBox="0 0 24 24" aria-hidden>
      <Path fill="#4285F4" d="M22 12.2c0-.7-.1-1.4-.2-2H12v3.8h5.6a4.8 4.8 0 01-2.1 3.1v2.6h3.4c2-1.8 3.1-4.5 3.1-7.5z" />
      <Path fill="#34A853" d="M12 22c2.8 0 5.2-.9 6.9-2.5l-3.4-2.6c-.9.6-2.1 1-3.5 1-2.7 0-5-1.8-5.8-4.3H2.7v2.7A10 10 0 0012 22z" />
      <Path fill="#FBBC05" d="M6.2 13.6a6 6 0 010-3.9V7H2.7a10 10 0 000 9z" />
      <Path fill="#EA4335" d="M12 6c1.5 0 2.9.5 4 1.5l3-3A10 10 0 002.7 7l3.5 2.7C7 7.8 9.3 6 12 6z" />
    </Svg>
  );
}
