// P1-UX-01: the app's pictures (ADR-055). They only decorate: the words beside them say everything, so screen readers skip them.
import React from 'react';
import { Image, type ImageStyle, type StyleProp } from 'react-native';

export const ART = {
  building: require('../../assets/art/building.webp'), owner: require('../../assets/art/owner.webp'), tenant: require('../../assets/art/tenant.webp'), caretaker: require('../../assets/art/caretaker.webp'),
  keys: require('../../assets/art/keys.webp'), home: require('../../assets/art/home.webp'), family: require('../../assets/art/family.webp'), bachelors: require('../../assets/art/bachelors.webp'),
  paid: require('../../assets/art/paid.webp'), complaints: require('../../assets/art/nocomplaints.webp'), notices: require('../../assets/art/nonotices.webp'), property: require('../../assets/art/property.webp'),
  meters: require('../../assets/art/meters.webp'), received: require('../../assets/art/received.webp'), welcome: require('../../assets/art/welcome.webp'), roomphotos: require('../../assets/art/roomphotos.webp'),
};
export type ArtName = keyof typeof ART;
export const Art = ({ pic, size, style }: { pic: ArtName; size: number; style?: StyleProp<ImageStyle> }) => <Image testID={'art-' + pic} aria-hidden source={ART[pic]} resizeMode="contain" style={[{ width: size, height: size }, style]} />;
/** P1-UX-05: the app's own logo, the red account book. */
export const AppLogo = ({ size }: { size: number }) => <Image testID="appLogo" aria-hidden source={require('../../assets/logo.webp')} style={{ width: size, height: size, borderRadius: size * 0.28 }} />;
/** The picture of an empty page, by the icon it already has. Searches without a result and small lists keep the icon. */
export const artOf: Record<string, ArtName> = {
  build_outlined: 'complaints', campaign_outlined: 'notices', notifications_none: 'notices', apartment_outlined: 'property', door_front_door_outlined: 'property', bolt: 'meters', task_alt: 'paid', check: 'paid',
  receipt_long_outlined: 'paid', payments_outlined: 'received', account_balance_wallet_outlined: 'received', people_outline: 'family', family_restroom: 'family', event_outlined: 'home', description_outlined: 'welcome',
};
