// Port of admin_web/lib/validators.dart (the mobile rule is indianMobile in format.ts).
export const Rules = {
  email: (v: string) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v.trim()),
  /** ≥ 8 characters with a letter and a number. */
  password: (v: string) => v.length >= 8 && /[A-Za-z]/.test(v) && /\d/.test(v),
  prefix: (v: string) => /^[A-Z0-9-]{1,10}$/.test(v.trim()),
  upi: (v: string) => !v.trim() || /^[\w.-]+@\w+$/.test(v.trim()),
};
