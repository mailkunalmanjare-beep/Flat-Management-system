// One way to call from every screen: a phone opens its dialer; a computer, which usually cannot call, shows the number.
import { setStringAsync } from 'expo-clipboard';
import React from 'react';
import { phoneLabel } from '../core/format';
import { canCall, openUrl } from '../device';
import { Col, T } from './base';
import { Ic } from './icons';
import { Dialog, openDialog, toast } from './overlay';
import { C } from './theme';

type Words = { callTitle: (name: any) => string; callHelp: string; copyNumber: string; copied: string; callFromHere: string };
export function call(phone: string, name: string, t: Words) {
  if (canCall()) return openUrl('tel:' + phone, true);
  return void openDialog((close) => (
    <Dialog title={t.callTitle(name)} icon={<Ic n="call_outlined" size={40} color={C.success} />} close={() => close()} actions={[
      { label: t.callFromHere, kind: 'text', onPress: () => openUrl('tel:' + phone, true) }, { label: 'WhatsApp', icon: 'chat_outlined', kind: 'outlined', onPress: () => openUrl('https://wa.me/' + phone.replace('+', '')) },
      { label: t.copyNumber, icon: 'copy', onPress: async () => { await setStringAsync(phone); toast(t.copied); } },
    ]}><Col gap={8}><T s={28} w={600} center sel testID="callNumber">{phoneLabel(phone)}</T><T center c={C.textMuted}>{t.callHelp}</T></Col></Dialog>
  ));
}
