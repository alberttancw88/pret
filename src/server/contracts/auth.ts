// PRET contract — Auth Server Action inputs (W3-002 H1). Types + zod only (client-safe).
// Implementations: src/server/actions/auth.ts ('use server'): signIn, requestPasswordReset, acceptInvite.
//
// CAPTCHA (Cloudflare Turnstile, ADR-0014 / security review H1):
// - The sign-in, forgot-password and accept-invite forms render the Turnstile widget ONLY when
//   NEXT_PUBLIC_TURNSTILE_SITE_KEY is set, and pass the widget's token as `captchaToken`.
// - The server forwards it to Supabase Auth (`options.captchaToken`). Supabase verifies it when Auth →
//   Attack Protection → CAPTCHA is switched on; when that is off the token is ignored.
// - When the site key is NOT set, omit `captchaToken` (or send null/''): everything works as before.
// - A token is single-use: after ANY failed submit the form must reset the widget (turnstile.reset()) and wait
//   for a fresh token before the next submit.
// - Failure `code: 'captcha'` (CAPTCHA_ERROR text) means "security check missing / failed / expired":
//   reset the widget and let the user try again. It never counts as a failed password attempt.
import { z } from 'zod';

export const CAPTCHA_TOKEN_FIELD = 'captchaToken' as const;
export const CAPTCHA_ERROR = 'Please complete the security check and try again.';

/** Optional Turnstile token; '' and null mean "no token". */
export const captchaTokenSchema = z.preprocess(
  (v) => (typeof v === 'string' && v.trim() === '' ? undefined : v ?? undefined),
  z.string().trim().max(4096).optional(),
);

/** signIn(input) */
export type SignInInput = { email: string; password: string; captchaToken?: string | null };
/** requestPasswordReset(input) */
export type PasswordResetRequestInput = { email: string; captchaToken?: string | null };
/** acceptInvite(input) — the token is used for the sign-in that follows account creation */
export type AcceptInviteInput = { token: string; password: string; captchaToken?: string | null };

/** Extra field on the failure result of the three actions above (non-breaking: `{ ok: false, error, code? }`). */
export type AuthFailureCode = 'captcha';
