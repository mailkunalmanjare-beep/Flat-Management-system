import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import React from 'react';
import { Dimensions } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { pageCache } from '../src/core/cache';
import { Nav } from '../src/core/nav';
import { AppSession } from '../src/core/session';
import { closeAllLayers, OverlayHost } from '../src/ui/overlay';

export { act, fireEvent, screen, waitFor };
const metrics = { frame: { x: 0, y: 0, width: 360, height: 780 }, insets: { top: 0, left: 0, right: 0, bottom: 0 } };
export const size = (width: number, fontScale = 1, height = 780) => { const d = { width, height, scale: 1, fontScale }; Dimensions.set({ window: d, screen: d }); };
export async function show(ui: React.ReactElement) { await act(async () => closeAllLayers()); return render(<SafeAreaProvider initialMetrics={metrics}>{ui}<OverlayHost /></SafeAreaProvider>); }
/** Lets every answer of the sample server arrive. */
export const settle = async (n = 12) => { for (let i = 0; i < n; i++) await act(async () => { await new Promise((r) => setTimeout(r, 1)); }); };
export async function signedIn() { pageCache.clear(); const app = new AppSession(); await app.setSession('sample'); await settle(4); await app.reload(); return app; }
export const newNav = (path = '/') => { const n = new Nav(null); if (path !== '/') n.go(path); return n; };
export const tap = async (id: string) => { await fireEvent.press(screen.getByTestId(id)); await settle(); };
export const tapText = async (t: string | RegExp) => { const all = screen.getAllByText(t); await fireEvent.press(all[all.length - 1]); await settle(); };
export const type = async (id: string, v: string) => { await fireEvent.changeText(screen.getByTestId(id), v); };
/** Error boxes on the page. (Looking for the role finds only elements marked accessible, so it would never see one.) */
export const alerts = () => screen.container.queryAll((n: any) => n.props.role === 'alert').length;
export const texts = (x: RegExp) => screen.queryAllByText(x).map((n) => n.props.children);
