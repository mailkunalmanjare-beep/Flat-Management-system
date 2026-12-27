// A long form on a phone: one question on each page, with Back and Next always in the same place.
import React, { useState, type ReactNode } from 'react';
import { View } from 'react-native';
import t from '../l10n/owner';
import type { BtnProps } from './base';
import { Col, Row, T } from './base';
import { Dialog } from './overlay';
import { C } from './theme';

/** `body` may be a function that gets `next`, for an answer that is one tap. `ok` = may go on (shows its own mistakes). */
export type Step = { title: string; help?: string; body: ReactNode | ((next: () => void) => ReactNode); ok?: () => boolean; off?: boolean };
export function Steps({ title, steps, done, close }: { title: string; steps: Step[]; done: { label: string; off?: boolean; onPress: () => unknown }; close: () => void }) {
  const [now, setAt] = useState(0), at = Math.min(now, steps.length - 1), s = steps[at], last = at === steps.length - 1;
  const next = () => setAt(at + 1), check = () => (s.ok ? s.ok() : true);
  const actions: BtnProps[] = [
    { label: at ? t.back : t.cancel, kind: 'text', onPress: at ? () => setAt(at - 1) : () => close() },
    last ? { label: done.label, testID: 'done', disabled: s.off || done.off, onPress: async () => { if (check()) await done.onPress(); } } : { label: t.next, testID: 'next', disabled: s.off, onPress: () => { if (check()) next(); } },
  ];
  return (
    <Dialog key={at} title={title} close={() => close()} actions={actions}>
      <Col gap={18}>
        <Col gap={8}>
          <Row gap={6}>{steps.map((_, i) => <View key={i} style={{ flex: 1, height: 5, borderRadius: 3, backgroundColor: i <= at ? C.primary : C.border }} />)}</Row>
          <T s={13} c={C.textMuted}>{t.stepOf(at + 1, steps.length)}</T>
          <T s={22} w={600} lh={1.3} h>{s.title}</T>{s.help && <T c={C.textSecondary}>{s.help}</T>}
        </Col>
        {typeof s.body === 'function' ? s.body(next) : s.body}
      </Col>
    </Dialog>
  );
}
