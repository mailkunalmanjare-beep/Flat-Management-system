// Ports of admin_web/lib/{app,router}.dart: the owner app's pages and who may see them.
import React, { useEffect } from 'react';
import { lang } from '../core/lang';
import type { Nav } from '../core/nav';
import { ownerRedirect } from '../core/redirects';
import type { AppSession } from '../core/session';
import { use } from '../core/store';
import { LoadingScreen } from '../ui/auth';
import { Routes } from '../ui/routes';
import { isWeb, productName } from '../ui/theme';
import { caretakerPages } from './caretaker_app';
import { CaretakersScreen } from './caretakers';
import { AgreementsScreen } from './agreement';
import { ApplyAgreementScreen, OwnerDetailsScreen } from './agreement_apply';
import { ForgotPasswordScreen, LoginScreen, NewPasswordScreen } from './auth';
import { FlatScreen } from './flat';
import { HomeScreen, MoreScreen } from './home';
import { CollectionScreen, LateScreen, LeasesEndingScreen } from './home_phone';
import { OccupantScreen } from './kyc';
import { MetersScreen } from './meters';
import { ExpensesScreen } from './expenses';
import { InvoicesScreen } from './bills';
import { InvoiceScreen, OccupantsScreen, PaymentsScreen } from './money';
import { OnboardingScreen } from './onboarding';
import { PoliceScreen } from './police';
import { FlatsScreen, PropertiesScreen, PropertyScreen } from './properties';
import { ResidentsScreen } from './residents';
import { MfaScreen, SecurityScreen } from './security';
import { RoomPhotosScreen } from './room_photos';
import { SettingsScreen } from './settings';
import { OwnerCtx, parentOf } from './ui';
import { ReportsScreen } from './reports';
import { ComplaintScreen, ComplaintsScreen, NoticesScreen } from './work';

const pages = {
  '/': () => <HomeScreen />, '/late': () => <LateScreen />, '/leases-ending': () => <LeasesEndingScreen />, '/collection': () => <CollectionScreen />, '/more': () => <MoreScreen />, '/security': () => <SecurityScreen />, '/properties': () => <PropertiesScreen />, '/properties/:id': () => <PropertyScreen />, '/flats': () => <FlatsScreen />, '/flats/:id': () => <FlatScreen />,
  '/occupants': () => <OccupantsScreen />, '/occupants/:id': () => <OccupantScreen />, '/invoices': () => <InvoicesScreen />, '/invoices/:id': () => <InvoiceScreen />, '/payments': () => <PaymentsScreen />, '/meters': () => <MetersScreen />, '/expenses': () => <ExpensesScreen />,
  '/complaints': () => <ComplaintsScreen />, '/complaints/:id': () => <ComplaintScreen />, '/residents': () => <ResidentsScreen />, '/police': () => <PoliceScreen />, '/agreements': () => <AgreementsScreen />, '/agreements/apply': () => <ApplyAgreementScreen />, '/agreements/owner': () => <OwnerDetailsScreen />,
  '/notices': () => <NoticesScreen />, '/reports': () => <ReportsScreen />, '/settings': () => <SettingsScreen />, '/caretakers': () => <CaretakersScreen />, '/room-photos/:id': () => <RoomPhotosScreen />,
};
type Props = { s: AppSession; nav: Nav; residentSignIn?: (refreshToken: string) => Promise<unknown>; notice?: string | null };
export function OwnerApp({ s, nav, residentSignIn, notice }: Props) {
  use(s);
  const language = use(lang).code; // the key draws every page again in the new language
  const caretaker = s.me?.role === 'CARETAKER'; // their own four pages, and none of the owner's
  nav.parentOf = caretaker ? (p) => (p === '/' ? null : '/') : parentOf;
  const brand = s.me?.organization?.brand ?? productName;
  useEffect(() => { if (isWeb && typeof document !== 'undefined') document.title = brand; }, [brand]);
  const table = { ...(caretaker ? caretakerPages : pages), '/login': () => <LoginScreen s={s} residentSignIn={residentSignIn} notice={notice} />, '/forgot-password': () => <ForgotPasswordScreen />, '/reset-password': () => <NewPasswordScreen s={s} />, '/mfa': () => <MfaScreen s={s} />, '/onboarding': () => <OnboardingScreen s={s} /> };
  return <OwnerCtx.Provider key={language} value={s}><Routes nav={nav} table={table} redirect={(p) => ownerRedirect(s.status, s.recovering, p)} loading={<LoadingScreen error={s.error} onRetry={s.reload} onSignOut={s.signOut} />} /></OwnerCtx.Provider>;
}
