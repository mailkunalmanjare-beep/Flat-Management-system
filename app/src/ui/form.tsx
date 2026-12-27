// Form fields with Flutter's Form behaviour: rules run on save, then while typing in a field that showed an error.
import React, { useRef, useState, type ReactNode } from 'react';
import { Pressable, ScrollView, Switch as RNSwitch, TextInput, View, type TextInputProps } from 'react-native';
import { uiWords } from '../core/lang';
import { fmtDate, isoDate, toDate, two } from '../core/format';
import { Btn, IconBtn, Row, T } from './base';
import { Ic } from './icons';
import { Dialog, Menu, openDialog } from './overlay';
import { useReveal } from './scroller';
import { C, FONT, isWeb, R } from './theme';

export type Rule = (v: any) => string | null | undefined | false;
export class FormState<V extends Record<string, any>> {
  err: Record<string, string | undefined> = {};
  rules: Record<string, Rule | undefined> = {};
  /** Brings a field into view. */
  spots: Record<string, (() => void) | undefined> = {};
  constructor(public v: V, private draw: () => void) {}
  set = (p: Partial<V>) => { this.v = { ...this.v, ...p }; for (const k in p) if (this.err[k]) this.err[k] = this.rules[k]?.(p[k]) || undefined; this.draw(); };
  /** Checks the fields that are on the screen. */
  ok = (): boolean => { this.err = {}; for (const k in this.rules) { const e = this.rules[k]?.((this.v as any)[k]); if (e) this.err[k] = e; } this.draw(); const bad = Object.keys(this.err)[0]; if (bad) this.spots[bad]?.(); return !bad; };
  fail = (k: string, e: string) => { this.err = { ...this.err, [k]: e }; this.draw(); };
}
export function useForm<V extends Record<string, any>>(init: V | (() => V)): FormState<V> {
  const [, draw] = useState(0), ref = useRef<FormState<V>>(null);
  ref.current ??= new FormState(typeof init === 'function' ? (init as () => V)() : init, () => draw((n) => n + 1));
  return ref.current;
}
type Bound = { f: FormState<any>; k: string; rule?: Rule };
/** Registers the rule while the field is on the screen. */
function Bind({ f, k, rule, children }: Bound & { children: ReactNode }) {
  const ref = useRef<React.ComponentRef<typeof View>>(null), reveal = useReveal();
  f.rules[k] = rule;
  React.useEffect(() => { f.rules[k] = rule; f.spots[k] = () => reveal(ref.current); return () => { delete f.rules[k]; delete f.spots[k]; delete f.err[k]; }; }, [f, k, reveal]); // eslint-disable-line react-hooks/exhaustive-deps
  return <View ref={ref} collapsable={false}>{children}</View>;
}

/** Border, label on the border, help or error text under it. */
export function Frame({ label, help, error, focus, children, off }: { label?: string; help?: string; error?: string | null; focus?: boolean; children: ReactNode; off?: boolean }) {
  return (
    <View style={{ marginTop: label ? 9 : 0, opacity: off ? 0.6 : 1 }}>
      <View style={{ borderWidth: focus ? 1.5 : 1, margin: focus ? 0 : 0.5, borderColor: error ? C.danger : focus ? C.primary : C.inputBorder, borderRadius: R.md, backgroundColor: C.surface, minHeight: 48, justifyContent: 'center' }}>{children}</View>
      {label && <View pointerEvents="none" style={{ position: 'absolute', top: -9, left: 10, right: 10, flexDirection: 'row' }}><T s={12} w={500} c={error ? C.danger : focus ? C.primary : C.textLabel} max={1} style={{ backgroundColor: C.surface, paddingHorizontal: 4 }}>{label}</T></View>}
      {(error || help) && <T s={12} c={error ? C.danger : C.textMuted} style={{ paddingHorizontal: 14, paddingTop: 4 }}>{error || help}</T>}
    </View>
  );
}
/** Only the 10 digits of an Indian mobile: nothing more can be typed; a pasted or filled-in +91 or 0 is dropped; also Hindi/Marathi digits. */
export function mobileDigits(v: string): string {
  const d = v.replace(/[०-९]/g, (x) => String(x.charCodeAt(0) - 0x966)).replace(/\D/g, '').replace(/^0+/, '');
  return (d.length >= 12 && d.startsWith('91') ? d.slice(2) : d).slice(0, 10);
}
export type InputProps = Omit<TextInputProps, 'value' | 'onChangeText' | 'onChange'> & { value: string; onChange: (v: string) => void; label?: string; help?: string; error?: string | null; prefix?: string; suffix?: ReactNode; lines?: number; off?: boolean; enter?: () => unknown; /** One large number in the middle. */ big?: boolean };
export function Input({ value, onChange, label, help, error, prefix, suffix, lines = 1, off, enter, big, ...p }: InputProps) {
  const [focus, setFocus] = useState(false);
  return (
    <Frame label={label} help={help} error={error} focus={focus} off={off}>
      <Row>
        {prefix && <T c={C.textSecondary} style={{ paddingLeft: 14 }}>{prefix}</T>}
        <TextInput {...p} aria-label={label ?? p['aria-label'] ?? p.placeholder} aria-invalid={!!error} value={value} onChangeText={prefix === '+91' ? (x) => onChange(mobileDigits(x)) : onChange} editable={!off} multiline={lines > 1} numberOfLines={lines > 1 ? lines : undefined} placeholderTextColor={C.textMuted}
          onFocus={(e) => { setFocus(true); p.onFocus?.(e); }} onBlur={(e) => { setFocus(false); p.onBlur?.(e); }} onSubmitEditing={enter && (() => enter())} submitBehavior={lines > 1 ? 'newline' : 'blurAndSubmit'}
          style={[{ flex: 1, minWidth: 0, fontFamily: FONT[400], fontSize: 14, color: C.text, paddingHorizontal: 14, paddingVertical: 11, paddingLeft: prefix ? 6 : 14, minHeight: lines > 1 ? 20 * lines + 24 : 46, textAlignVertical: lines > 1 ? 'top' : 'center' }, big && { fontFamily: FONT[600], fontSize: 30, textAlign: 'center', minHeight: 64, paddingHorizontal: 4, paddingLeft: 4 }, isWeb && ({ outlineStyle: 'none' } as any)]} />
        {suffix}
      </Row>
    </Frame>
  );
}
/** Text field of a form. */
export function Field({ f, k, rule, onChange, ...p }: Bound & Omit<InputProps, 'value' | 'onChange' | 'error'> & { onChange?: (v: string) => void }) {
  return <Bind f={f} k={k} rule={rule}><Input testID={k} {...p} value={String(f.v[k] ?? '')} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
}
export function PasswordField(p: Parameters<typeof Field>[0]) {
  const [show, setShow] = useState(false);
  return <Field autoCapitalize="none" autoCorrect={false} {...p} secureTextEntry={!show} suffix={<IconBtn n={show ? 'visibility_off' : 'visibility'} label={show ? uiWords.hidePassword : uiWords.showPassword} color={C.textSecondary} onPress={() => setShow(!show)} />} />;
}

export type Option<X = any> = { value: X; label: string };
/** Drop-down list. */
export function Select<X>({ value, options, onChange, label, help, error, off, hint, testID }: { value: X; options: Option<X>[]; onChange: (v: X) => void; label?: string; help?: string; error?: string | null; off?: boolean; hint?: string; testID?: string }) {
  const now = options.find((o) => o.value === value);
  return (
    <Menu match testID={testID} disabled={off} label={`${label ?? hint ?? ''}: ${now?.label ?? ''}`} items={options.map((o) => ({ label: o.label, on: o.value === value, onPress: () => onChange(o.value) }))}>
      <Frame label={label} help={help} error={error} off={off}><Row style={{ paddingLeft: 14, paddingRight: 10 }}><View style={{ flex: 1 }}><T max={1} c={now ? undefined : C.textMuted}>{now?.label ?? hint ?? ' '}</T></View><Ic n="expand_more" size={20} color={C.textSecondary} /></Row></Frame>
    </Menu>
  );
}
export function SelectField<X>({ f, k, rule, onChange, ...p }: Bound & Omit<Parameters<typeof Select<X>>[0], 'value' | 'error' | 'onChange'> & { onChange?: (v: X) => void }) {
  return <Bind f={f} k={k} rule={rule}><Select testID={k} {...p} value={f.v[k]} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
}

const DAYS = ['S', 'M', 'T', 'W', 'T', 'F', 'S'], MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
/** Calendar; resolves with yyyy-MM-dd or undefined. */
export const pickDate = (o: { value?: string | null; first: string; last: string; title?: string; cancel?: string }) => openDialog<string>((close) => <Calendar {...o} close={close} />);
function Calendar({ value, first, last, title, cancel = uiWords.cancel, close }: { value?: string | null; first: string; last: string; title?: string; cancel?: string; close: (v?: string) => void }) {
  const now = isoDate(new Date()), start = value ?? now, clamped = start < first ? first : start > last ? last : start;
  const [sel, setSel] = useState(clamped), [m, setM] = useState(clamped.slice(0, 7)), [years, setYears] = useState(false);
  const y = +m.slice(0, 4), mo = +m.slice(5) - 1, lead = new Date(y, mo, 1).getDay(), n = new Date(y, mo + 1, 0).getDate();
  const move = (d: number) => setM(isoDate(new Date(y, mo + d, 1)).slice(0, 7));
  const cell = (d: number) => {
    const iso = `${m}-${two(d)}`, off = iso < first || iso > last, on = iso === sel;
    return <Pressable key={d} role="button" aria-label={fmtDate(iso)} aria-selected={on} disabled={off} onPress={() => setSel(iso)} style={{ width: `${100 / 7}%`, height: 42, alignItems: 'center', justifyContent: 'center' }}><View style={{ width: 38, height: 38, borderRadius: 19, alignItems: 'center', justifyContent: 'center', backgroundColor: on ? C.primary : undefined, borderWidth: iso === now && !on ? 1 : 0, borderColor: C.primary }}><T c={on ? '#fff' : off ? C.hatch : C.text} w={on ? 600 : 400}>{d}</T></View></Pressable>;
  };
  const list = Array.from({ length: +last.slice(0, 4) - +first.slice(0, 4) + 1 }, (_, i) => +last.slice(0, 4) - i);
  return (
    <Dialog small width={320} title={title ?? fmtDate(sel)} close={() => close()} actions={[{ label: cancel, kind: 'text', onPress: () => close() }, { label: 'OK', testID: 'dateOk', onPress: () => close(sel) }]}>
      <Row>
        <Pressable role="button" onPress={() => setYears(!years)} style={{ flex: 1, flexDirection: 'row', alignItems: 'center', minHeight: 44 }}><T w={500}>{`${MONTHS[mo]} ${y}`}</T><Ic n={years ? 'arrow_drop_up' : 'arrow_drop_down'} size={22} /></Pressable>
        {!years && <><IconBtn n="chevron_left" label={uiWords.prevMonth} disabled={m <= first.slice(0, 7)} onPress={() => move(-1)} /><IconBtn n="chevron_right" label={uiWords.nextMonth} disabled={m >= last.slice(0, 7)} onPress={() => move(1)} /></>}
      </Row>
      {years ? (
        <ScrollView style={{ height: 290 }}><Row wrap>{list.map((v) => <Pressable key={v} role="button" onPress={() => { const t = `${v}-${m.slice(5)}`, c = t < first.slice(0, 7) ? first.slice(0, 7) : t > last.slice(0, 7) ? last.slice(0, 7) : t; setM(c); setYears(false); }} style={{ width: '33.3%', height: 44, alignItems: 'center', justifyContent: 'center' }}><View style={{ paddingHorizontal: 16, paddingVertical: 5, borderRadius: 99, backgroundColor: v === y ? C.primary : undefined }}><T c={v === y ? '#fff' : undefined}>{v}</T></View></Pressable>)}</Row></ScrollView>
      ) : (
        <Row wrap style={{ height: 290, alignContent: 'flex-start' }}>{DAYS.map((d, i) => <View key={'d' + i} style={{ width: `${100 / 7}%`, height: 32, alignItems: 'center', justifyContent: 'center' }}><T s={12} c={C.textMuted}>{d}</T></View>)}{Array.from({ length: lead }, (_, i) => <View key={'e' + i} style={{ width: `${100 / 7}%`, height: 42 }} />)}{Array.from({ length: n }, (_, i) => cell(i + 1))}</Row>
      )}
    </Dialog>
  );
}
type DateProps = { value: string | null | undefined; onChange: (v: string | null) => void; label: string; first?: string; last?: string; /** Where the calendar opens while empty. */ start?: string; error?: string | null; help?: string; clear?: boolean; off?: boolean; testID?: string };
export function DateInput({ value, onChange, label, first = '1920-01-01', last = '2100-12-31', start, error, help, clear, off, testID }: DateProps) {
  const open = async () => { const d = await pickDate({ value: value ?? start, first, last }); if (d) onChange(d); };
  return (
    <Pressable testID={testID} role="button" aria-label={`${label}: ${value ? fmtDate(value) : ''}`} disabled={off} onPress={open}>
      <Frame label={label} error={error} help={help} off={off}><Row style={{ paddingLeft: 14, paddingRight: clear && value ? 0 : 12 }}><View style={{ flex: 1 }}><T>{value ? fmtDate(value) : ' '}</T></View>{clear && value ? <IconBtn n="close" label={uiWords.clear} size={18} onPress={() => onChange(null)} /> : <Ic n="event" color={C.textSecondary} />}</Row></Frame>
    </Pressable>
  );
}
export function DateField({ f, k, rule, onChange, ...p }: Bound & Omit<DateProps, 'value' | 'onChange' | 'error'> & { onChange?: (v: string | null) => void }) {
  return <Bind f={f} k={k} rule={rule}><DateInput testID={k} {...p} value={f.v[k]} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
}

export function Check({ on, onChange, label, sub, error, radio, off, testID }: { on: boolean; onChange: (v: boolean) => void; label: ReactNode; sub?: ReactNode; error?: string | null; radio?: boolean; off?: boolean; testID?: string }) {
  return (
    <Pressable testID={testID} role={radio ? 'radio' : 'checkbox'} aria-checked={on} aria-label={typeof label === 'string' ? label : undefined} disabled={off} onPress={() => onChange(!on)} style={{ flexDirection: 'row', gap: 12, alignItems: 'center', minHeight: 48, paddingVertical: 4, opacity: off ? 0.5 : 1 }}>
      <Ic n={radio ? (on ? 'radio_button_checked' : 'radio_button_off') : on ? 'check_box' : 'check_box_outline_blank'} size={22} color={on ? C.primary : error ? C.danger : C.textSecondary} />
      <View style={{ flex: 1 }}>{typeof label === 'string' ? <T>{label}</T> : label}{typeof sub === 'string' ? <T s={12} c={C.textMuted}>{sub}</T> : sub}{error && <T s={12} c={C.danger}>{error}</T>}</View>
    </Pressable>
  );
}
export function Toggle({ on, onChange, label, sub, off }: { on: boolean; onChange: (v: boolean) => void; label: string; sub?: string; off?: boolean }) {
  return <Row gap={12} style={{ minHeight: 52 }}><View style={{ flex: 1 }}><T>{label}</T>{sub && <T s={12} c={C.textMuted}>{sub}</T>}</View><RNSwitch aria-label={label} value={on} disabled={off} onValueChange={onChange} trackColor={{ true: C.primary, false: C.hatch }} thumbColor="#fff" {...(isWeb ? ({ activeThumbColor: '#fff' } as any) : {})} /></Row>;
}
/** Grey track with the chosen part white. */
export function Segmented<X>({ value, options, onChange, off }: { value: X; options: Option<X>[]; onChange: (v: X) => void; off?: boolean }) {
  return <Row wrap style={{ backgroundColor: C.surfaceAlt, borderRadius: 24, padding: 4, alignSelf: 'flex-start' }}>{options.map((o, i) => { const on = o.value === value; return <Pressable key={i} role="button" aria-selected={on} disabled={off} onPress={() => onChange(o.value)} style={{ minHeight: 38, paddingHorizontal: 14, justifyContent: 'center', borderRadius: 99, backgroundColor: on ? C.surface : undefined, boxShadow: on ? '0 2px 6px rgba(0,0,0,0.06)' : undefined }}><T s={13} w={500} c={on ? C.text : C.textSecondary}>{o.label}</T></Pressable>; })}</Row>;
}
/** A form in a dialog; `save` throws to stay open with the message shown. */
export function FormDialog({ title, close, save, f, children, saveLabel = uiWords.save, cancelLabel = uiWords.cancel, width, danger, off }: { title: string; close: (v?: any) => void; save: () => Promise<unknown>; f?: FormState<any>; children?: ReactNode; saveLabel?: string; cancelLabel?: string; width?: number; danger?: boolean; off?: boolean }) {
  return <Dialog title={title} width={width} close={() => close()} actions={[{ label: cancelLabel, kind: 'text', onPress: () => close() }, { label: saveLabel, danger, disabled: off, testID: 'save', onPress: async () => { if (f && !f.ok()) return; const r = await save(); close(r ?? true); } }]}><View style={{ gap: 14 }}>{children}</View></Dialog>;
}
export { Bind, Btn, toDate };
