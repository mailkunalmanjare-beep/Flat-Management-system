// A scroll view that can bring one field into view (Flutter's Scrollable.ensureVisible).
import React, { createContext, useCallback, useContext, useRef } from 'react';
import { ScrollView, View, type ScrollViewProps } from 'react-native';

type Node = React.ComponentRef<typeof View>;
const ScrollTo = createContext<(n: Node | null) => void>(() => {});
export const useReveal = () => useContext(ScrollTo);
export function Scroller({ children, ...p }: ScrollViewProps) {
  const scroll = useRef<React.ComponentRef<typeof ScrollView>>(null), inner = useRef<Node>(null);
  const reveal = useCallback((n: Node | null) => { if (n && inner.current) n.measureLayout(inner.current, (_x, y) => scroll.current?.scrollTo({ y: Math.max(0, y - 80), animated: true })); }, []);
  return <ScrollTo.Provider value={reveal}><ScrollView ref={scroll} keyboardShouldPersistTaps="handled" {...p}><View ref={inner} collapsable={false}>{children}</View></ScrollView></ScrollTo.Provider>;
}
