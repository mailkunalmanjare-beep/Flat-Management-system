// Request checks, like the Jakarta annotations on the Java records: the first problem → 400 VALIDATION_FAILED with its field path.
import { isDate, today } from "./dates.ts";
import { fail, invalid, isUuid } from "./http.ts";

export type V<T> = (x: unknown, path: string) => T;
const at = (path: string, k: string) => path ? `${path}.${k}` : k;
const type = (path: string): never => fail(400, "VALIDATION_FAILED", "This value is not valid", path);

/** The value must be there (@NotNull). */
export const need = <T>(v: V<T | null>, message = "must not be null"): V<T> => (x, p) => v(x, p) ?? invalid(message, p);
export const str = (o: { min?: number; max?: number; re?: RegExp; msg?: string } = {}): V<string | null> => (x, p) => {
  if (x == null) return null;
  if (typeof x !== "string") return type(p);
  if (x.includes("\0")) return type(p);
  if (x.length < (o.min ?? 0) || x.length > (o.max ?? 10_000)) invalid(`size must be between ${o.min ?? 0} and ${o.max ?? 10_000}`, p);
  if (o.re && !o.re.test(x)) invalid(o.msg ?? "This value is not valid", p);
  return x;
};
/** @NotBlank */
export const text = (o: Parameters<typeof str>[0] = {}): V<string> => (x, p) => {
  if (x == null || (typeof x === "string" && !x.trim())) invalid("must not be blank", p);
  return str(o)(x, p)!;
};
export const oneOf = (values: string, blankOk = false): V<string | null> => (x, p) => {
  if (x == null) return null; // a field left out is null too, never undefined
  if (blankOk && x === "") return "";
  return typeof x === "string" && values.split("|").includes(x) ? x : invalid("must be one of " + values.replaceAll("|", ", "), p);
};
export const int = (min = -2147483648, max = 2147483647, msg?: string): V<number | null> => (x, p) => {
  if (x == null || x === "") return null;
  const n = typeof x === "string" && /^-?\d+$/.test(x) ? Number(x) : x;
  if (typeof n !== "number" || !Number.isInteger(n)) return type(p);
  if (n < min) invalid(msg ?? `must be greater than or equal to ${min}`, p);
  if (n > max) invalid(msg ?? `must be less than or equal to ${max}`, p);
  return n;
};
/** A decimal, kept as exact text. */
export const dec = (min: number, max: number, msg?: string): V<string | null> => (x, p) => {
  if (x == null || x === "") return null;
  const s = String(x);
  if ((typeof x !== "number" && typeof x !== "string") || !/^-?\d{1,15}(\.\d{1,12})?$/.test(s)) return type(p);
  if (Number(s) < min) invalid(msg ?? `must be greater than or equal to ${min}`, p);
  if (Number(s) > max) invalid(`must be less than or equal to ${max}`, p);
  return s;
};
export const bool: V<boolean> = (x, p) => x == null ? false : typeof x === "boolean" ? x : type(p);
export const uuid: V<string | null> = (x, p) => x == null ? null : isUuid(x) ? x.toLowerCase() : type(p);
export const date = (o: { past?: boolean } = {}): V<string | null> => (x, p) => {
  if (x == null || x === "") return null;
  if (typeof x !== "string" || !isDate(x)) return type(p);
  if (o.past && x >= today()) invalid("must be a past date", p);
  return x;
};
export const email = (max = 120): V<string | null> => (x, p) =>
  x === "" ? "" : str({ max, re: /^[^\s@]+@[^\s@]+$/, msg: "must be a well-formed email address" })(x, p);
export const list = <T>(item: V<T>, min = 0, max = 1000): V<T[] | null> => (x, p) => {
  if (x == null) return null;
  if (!Array.isArray(x)) return type(p);
  if (x.length < min || x.length > max) invalid(`size must be between ${min} and ${max}`, p);
  return x.map((v, i) => item(v, `${p}[${i}]`));
};
export const map = (key: RegExp, value: V<string | null>, max: number): V<Record<string, string> | null> => (x, p) => {
  if (x == null) return null;
  if (typeof x !== "object" || Array.isArray(x)) return type(p);
  const e = Object.entries(x);
  if (e.length > max) invalid(`size must be between 0 and ${max}`, p);
  return Object.fromEntries(e.map(([k, v]) => key.test(k) ? [k, value(v, `${p}[${k}]`) ?? ""] : type(p)));
};
export type Out<T> = T extends V<infer U> ? U : never;
export const obj = <S extends Record<string, V<any>>>(shape: S): V<{ [K in keyof S]: Out<S[K]> }> => (x, p) => {
  if (x == null || typeof x !== "object" || Array.isArray(x)) return type(p);
  return Object.fromEntries(Object.entries(shape).map(([k, v]) => [k, v((x as any)[k], at(p, k))])) as any;
};
export const maybe = <T>(v: V<T>): V<T | null> => (x, p) => x == null ? null : v(x, p);

/** Indian mobile in E.164. */
export const PHONE = /^\+91[6-9]\d{9}$/;
export const PHONE_OR_BLANK = /^$|^\+91[6-9]\d{9}$/;
export const PHONE_MSG = "Enter a 10-digit Indian mobile number";
