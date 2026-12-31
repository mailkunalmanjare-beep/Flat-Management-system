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

/** What a field asks, as a small picture for people who read little. By the field's own name; `icon` on the field wins. */
const ICONS: [RegExp, string][] = [
  [/email/i, 'mail_outline'], [/password|secret|keyId|hook/i, 'lock_outline'], [/city|state|pincode|address/i, 'place_outlined'], [/last4|idType|proofType|gst|occupation/i, 'badge_outlined'],
  [/relation|members|relative/i, 'family_restroom'], [/property|^org$/i, 'apartment_outlined'], [/flat|^number$/i, 'door_front_door_outlined'], [/^(meter|reading|rate)$/i, 'bolt'],
  [/name|^(first|middle|last|occupant)$/i, 'person_outline'], [/^(mode|reference|utr|upi|ifsc)$/i, 'payments_outlined'], [/category|^type$|feeType/i, 'category_outlined'], [/language|messages/i, 'translate'], [/vendor|contact/i, 'person_outline'], [/^(days|due|dueDay|lead|grace|visit|offsets)$/, 'event'], [/^(floor|maxFlats)$/, 'layers_outlined'], [/note|reason|title|message|description|purpose|label/i, 'edit_note'],
];
export const iconOf = (k: string): string | undefined => ICONS.find(([r]) => r.test(k))?.[1];

/** A clear label, a large box under it, and help or the mistake under the box. Without a label (search, small lists) the box is lower. */
export function Frame({ label, help, error, focus, children, off, icon, prefix }: { label?: string; help?: string; error?: string | null; focus?: boolean; children: ReactNode; off?: boolean; icon?: string; prefix?: string }) {
  const [w, setW] = useState(0), narrow = w > 0 && w < 170; // the answer needs the room more than the icon
  return (
    <View style={{ opacity: off ? 0.6 : 1 }}>
      {label && <T s={14} w={500} c={error ? C.danger : C.text} max={2} style={{ paddingLeft: 2, paddingBottom: 6 }}>{label}</T>}
      <View onLayout={(e) => setW(e.nativeEvent.layout.width)} style={{ flexDirection: 'row', alignItems: 'stretch', overflow: 'hidden', borderWidth: 1.5, borderColor: error ? C.danger : focus ? C.primary : C.fieldBorder, borderRadius: R.md, backgroundColor: error ? C.fieldError : focus ? C.surface : C.field, minHeight: label ? 54 : 48, ...(focus && { boxShadow: `0 0 0 4px ${error ? C.dangerSoft : C.primarySoft}` }) }}>
        {prefix ? <View style={{ minWidth: 46, paddingHorizontal: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: C.primarySoft }}><T s={16} w={600} c={C.primaryDark}>{prefix}</T></View> : icon && !narrow ? <View style={{ width: 42, paddingLeft: 12, alignItems: 'center', justifyContent: 'center' }}><Ic n={icon} size={22} color={error ? C.danger : focus ? C.primary : C.textSecondary} /></View> : null}
        <View style={{ flex: 1, minWidth: 0, justifyContent: 'center' }}>{children}</View>
      </View>
      {(error || help) && <View testID={error ? 'fieldError' : undefined} aria-live={error ? 'polite' : undefined} style={{ flexDirection: 'row', gap: 6, paddingHorizontal: 2, paddingTop: 6 }}>{error && <Ic n="error_outline" size={18} color={C.danger} />}<T s={13} w={error ? 500 : 400} c={error ? C.danger : C.textMuted} style={{ flex: 1 }}>{error || help}</T></View>}
    </View>
  );
}
/** Only the 10 digits of an Indian mobile: nothing more can be typed; a pasted or filled-in +91 or 0 is dropped; also Hindi/Marathi digits. */
export function mobileDigits(v: string): string {
  const d = v.replace(/[०-९]/g, (x) => String(x.charCodeAt(0) - 0x966)).replace(/\D/g, '').replace(/^0+/, '');
  return (d.length >= 12 && d.startsWith('91') ? d.slice(2) : d).slice(0, 10);
}
export type InputProps = Omit<TextInputProps, 'value' | 'onChangeText' | 'onChange'> & { value: string; onChange: (v: string) => void; label?: string; help?: string; error?: string | null; prefix?: string; icon?: string; suffix?: ReactNode; lines?: number; off?: boolean; enter?: () => unknown; /** One large number in the middle. */ big?: boolean };
export function Input({ value, onChange, label, help, error, prefix, icon, suffix, lines = 1, off, enter, big, ...p }: InputProps) {
  const [focus, setFocus] = useState(false), lead = !!prefix || (!!icon && lines === 1);
  return (
    <Frame label={label} help={help} error={error} focus={focus} off={off} prefix={prefix} icon={lines === 1 ? icon : undefined}>
      <Row>
        <TextInput {...p} aria-label={label ?? p['aria-label'] ?? p.placeholder} aria-invalid={!!error} value={value} onChangeText={prefix === '+91' ? (x) => onChange(mobileDigits(x)) : onChange} editable={!off} multiline={lines > 1} numberOfLines={lines > 1 ? lines : undefined} placeholderTextColor={C.textMuted}
          onFocus={(e) => { setFocus(true); p.onFocus?.(e); }} onBlur={(e) => { setFocus(false); p.onBlur?.(e); }} onSubmitEditing={enter && (() => enter())} submitBehavior={lines > 1 ? 'newline' : 'blurAndSubmit'}
          style={[{ flex: 1, minWidth: 0, fontFamily: FONT[400], fontSize: 16, color: C.text, paddingHorizontal: 14, paddingVertical: 11, paddingLeft: lead ? 10 : 14, minHeight: lines > 1 ? 24 * lines + 26 : label ? 51 : 45, textAlignVertical: lines > 1 ? 'top' : 'center' }, big && { fontFamily: FONT[600], fontSize: 30, textAlign: 'center', minHeight: 64, paddingHorizontal: 4, paddingLeft: 4 }, isWeb && ({ outlineStyle: 'none' } as any)]} />
        {suffix ?? (prefix === '+91' && /^\d{10}$/.test(value) && !error && <View testID="mobileDone" style={{ paddingRight: 14 }}><Ic n="check_circle" size={22} color={C.success} /></View>)}
      </Row>
    </Frame>
  );
}
/** Text field of a form. */
export function Field({ f, k, rule, onChange, ...p }: Bound & Omit<InputProps, 'value' | 'onChange' | 'error'> & { onChange?: (v: string) => void }) {
  return <Bind f={f} k={k} rule={rule}><Input testID={k} icon={iconOf(k)} {...p} value={String(f.v[k] ?? '')} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
}
export function PasswordField(p: Parameters<typeof Field>[0]) {
  const [show, setShow] = useState(false);
  return <Field autoCapitalize="none" autoCorrect={false} {...p} secureTextEntry={!show} suffix={<IconBtn n={show ? 'visibility_off' : 'visibility'} label={show ? uiWords.hidePassword : uiWords.showPassword} color={C.textSecondary} onPress={() => setShow(!show)} />} />;
}

export type Option<X = any> = { value: X; label: string };
/** Drop-down list. */
export function Select<X>({ value, options, onChange, label, help, error, off, hint, icon, testID }: { icon?: string; value: X; options: Option<X>[]; onChange: (v: X) => void; label?: string; help?: string; error?: string | null; off?: boolean; hint?: string; testID?: string }) {
  const now = options.find((o) => o.value === value);
  return (
    <Menu match title={label ?? hint} testID={testID} disabled={off} label={`${label ?? hint ?? ''}: ${now?.label ?? ''}`} items={options.map((o) => ({ label: o.label, on: o.value === value, onPress: () => onChange(o.value) }))}>
      <Frame label={label} help={help} error={error} off={off} icon={icon}><Row style={{ paddingLeft: icon ? 10 : 14, paddingRight: 10 }}><View style={{ flex: 1 }}><T s={label ? 16 : 14} max={1} c={now ? undefined : C.textMuted}>{now?.label ?? hint ?? uiWords.choose}</T></View><Ic n="expand_more" size={label ? 24 : 20} color={C.textSecondary} /></Row></Frame>
    </Menu>
  );
}
export function SelectField<X>({ f, k, rule, onChange, ...p }: Bound & Omit<Parameters<typeof Select<X>>[0], 'value' | 'error' | 'onChange'> & { onChange?: (v: X) => void }) {
  return <Bind f={f} k={k} rule={rule}><Select testID={k} icon={iconOf(k)} {...p} value={f.v[k]} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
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
      <Frame label={label} error={error} help={help} off={off} icon="event"><Row style={{ paddingLeft: 10, paddingRight: clear && value ? 0 : 10 }}><View style={{ flex: 1 }}><T s={16} max={1} c={value ? undefined : C.textMuted}>{value ? fmtDate(value) : uiWords.choose}</T></View>{clear && value ? <IconBtn n="close" label={uiWords.clear} size={20} onPress={() => onChange(null)} /> : <Ic n="expand_more" size={24} color={C.textSecondary} />}</Row></Frame>
    </Pressable>
  );
}
export function DateField({ f, k, rule, onChange, ...p }: Bound & Omit<DateProps, 'value' | 'onChange' | 'error'> & { onChange?: (v: string | null) => void }) {
  return <Bind f={f} k={k} rule={rule}><DateInput testID={k} {...p} value={f.v[k]} error={f.err[k]} onChange={(v) => { f.set({ [k]: v }); onChange?.(v); }} /></Bind>;
}

export function Check({ on, onChange, label, sub, error, radio, off, testID }: { on: boolean; onChange: (v: boolean) => void; label: ReactNode; sub?: ReactNode; error?: string | null; radio?: boolean; off?: boolean; testID?: string }) {
  return (
    <Pressable testID={testID} role={radio ? 'radio' : 'checkbox'} aria-checked={on} aria-label={typeof label === 'string' ? label : undefined} disabled={off} onPress={() => onChange(!on)} style={{ flexDirection: 'row', gap: 12, alignItems: 'center', minHeight: 54, marginVertical: 3, paddingHorizontal: 14, paddingVertical: 10, borderWidth: 1.5, borderRadius: R.md, borderColor: error ? C.danger : on ? C.primary : C.fieldBorder, backgroundColor: on ? C.primarySoft : C.field, opacity: off ? 0.5 : 1 }}>
      <Ic n={radio ? (on ? 'radio_button_checked' : 'radio_button_off') : on ? 'check_box' : 'check_box_outline_blank'} size={24} color={on ? C.primary : error ? C.danger : C.textSecondary} />
      <View style={{ flex: 1 }}>{typeof label === 'string' ? <T s={15} w={on ? 500 : 400}>{label}</T> : label}{typeof sub === 'string' ? <T s={12} c={C.textMuted}>{sub}</T> : sub}{error && <T s={12} c={C.danger}>{error}</T>}</View>
    </Pressable>
  );
}
export function Toggle({ on, onChange, label, sub, off }: { on: boolean; onChange: (v: boolean) => void; label: string; sub?: string; off?: boolean }) {
  return <Row gap={12} style={{ minHeight: 52 }}><View style={{ flex: 1 }}><T>{label}</T>{sub && <T s={12} c={C.textMuted}>{sub}</T>}</View><RNSwitch aria-label={label} value={on} disabled={off} onValueChange={onChange} trackColor={{ true: C.primary, false: C.hatch }} thumbColor="#fff" {...(isWeb ? ({ activeThumbColor: '#fff' } as any) : {})} /></Row>;
}
/** A few short answers as large buttons, two on a line: one tap instead of a list. */
export function Choices<X>({ label, value, options, onChange }: { label: string; value: X; options: Option<X>[]; onChange: (v: X) => void }) {
  return (
    <View role="radiogroup" aria-label={label}>
      <T s={14} w={500} style={{ paddingLeft: 2, paddingBottom: 6 }}>{label}</T>
      <Row wrap gap={8}>{options.map((o) => { const on = o.value === value; return <Pressable key={String(o.value)} testID={'choice-' + o.value} role="radio" aria-checked={on} aria-label={o.label} onPress={() => onChange(o.value)} style={{ flexGrow: 1, flexBasis: '45%', minHeight: 52, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, paddingHorizontal: 10, paddingVertical: 8, borderWidth: 1.5, borderRadius: R.md, borderColor: on ? C.primary : C.fieldBorder, backgroundColor: on ? C.primarySoft : C.field }}>{on && <Ic n="check" size={18} color={C.primary} />}<T s={15} w={on ? 600 : 400} c={on ? C.primaryDark : undefined} center style={{ flexShrink: 1 }}>{o.label}</T></Pressable>; })}</Row>
    </View>
  );
}
/** Grey track with the chosen part white. */
export function Segmented<X>({ value, options, onChange, off }: { value: X; options: Option<X>[]; onChange: (v: X) => void; off?: boolean }) {
  return <Row wrap style={{ backgroundColor: C.surfaceAlt, borderRadius: 24, padding: 4, alignSelf: 'flex-start' }}>{options.map((o, i) => { const on = o.value === value; return <Pressable key={i} role="button" aria-selected={on} disabled={off} onPress={() => onChange(o.value)} style={{ minHeight: 38, paddingHorizontal: 14, justifyContent: 'center', borderRadius: 99, backgroundColor: on ? C.surface : undefined, boxShadow: on ? '0 2px 6px rgba(0,0,0,0.06)' : undefined }}><T s={13} w={500} c={on ? C.text : C.textSecondary}>{o.label}</T></Pressable>; })}</Row>;
}
/** A form in a dialog; `save` throws to stay open with the message shown. */
export function FormDialog({ title, close, save, f, children, saveLabel = uiWords.save, cancelLabel = uiWords.cancel, width, danger, off }: { title: string; close: (v?: any) => void; save: () => Promise<unknown>; f?: FormState<any>; children?: ReactNode; saveLabel?: string; cancelLabel?: string; width?: number; danger?: boolean; off?: boolean }) {
  return <Dialog title={title} width={width} close={() => close()} actions={[{ label: cancelLabel, kind: 'text', onPress: () => close() }, { label: saveLabel, danger, disabled: off, testID: 'save', onPress: async () => { if (f && !f.ok()) return; const r = await save(); close(r ?? true); } }]}><View style={{ gap: 18 }}>{children}</View></Dialog>;
}
export { Bind, Btn, toDate };
