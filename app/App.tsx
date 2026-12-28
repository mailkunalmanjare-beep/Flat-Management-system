// The one start file of all four builds. EXPO_PUBLIC_APP is put in while building, so a website only holds its own screens.
import { useFonts } from 'expo-font';
import { StatusBar } from 'expo-status-bar';
import React, { useEffect, useState, type ComponentType } from 'react';
import { View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { Nav } from './src/core/nav';
import { OverlayHost } from './src/ui/overlay';
import { C, isWeb } from './src/ui/theme';

// the sample data must be there before the session reads anything
if (process.env.EXPO_PUBLIC_DEMO) require('./src/demo/start');
let Main: ComponentType<{ nav: Nav }>;
if (process.env.EXPO_PUBLIC_APP === 'owner') Main = require('./src/owner/main').default;
else if (process.env.EXPO_PUBLIC_APP === 'tenant') Main = require('./src/tenant/main').default;
else if (process.env.EXPO_PUBLIC_APP === 'ops') Main = require('./src/ops/main').default;
else Main = require('./src/mobile/main').default;

export default function App() {
  const [nav] = useState(() => new Nav(isWeb ? window : null));
  const [fonts, failed] = useFonts(isWeb ? {} : { // websites: public/index.html
    Poppins: require('./assets/fonts/Poppins-Regular.ttf'), PoppinsMedium: require('./assets/fonts/Poppins-Medium.ttf'), PoppinsSemiBold: require('./assets/fonts/Poppins-SemiBold.ttf'),
  });
  useEffect(() => { if (failed) console.warn('fonts', failed); }, [failed]);
  return (
    <SafeAreaProvider>
      <StatusBar style="dark" />
      <View style={{ flex: 1, backgroundColor: C.background }}>{(isWeb || fonts || failed) && <Main nav={nav} />}<OverlayHost /></View>
    </SafeAreaProvider>
  );
}
