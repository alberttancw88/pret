// Content-Security-Policy for every page (M3 / QA-D-03, W3-002). Edge-safe: no node:* imports.
//
// Built per request in src/middleware.ts so scripts can be nonce-based:
//  - Next.js reads the nonce from the request's Content-Security-Policy header and stamps it
//    on its own inline and chunk scripts (pages must render dynamically — the root layout
//    reads headers(), which makes every route dynamic).
//  - 'strict-dynamic' lets those trusted scripts load further chunks and the Turnstile script.
//  - Styles use 'unsafe-inline': MUI/Emotion inject <style> tags and React sets style=""
//    attributes. Style injection cannot run script; the script policy is the XSS backstop.
// The other hardening headers (X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy,
// HSTS) are static and live in next.config.mjs.

export const TURNSTILE_ORIGIN = 'https://challenges.cloudflare.com';

function originOf(url: string | undefined): string | null {
  if (!url) return null;
  try {
    return new URL(url).origin;
  } catch {
    return null;
  }
}

export type CspOptions = {
  nonce: string;
  /** NEXT_PUBLIC_SUPABASE_URL — signed Storage URLs (receipt/PDF previews, uploads). */
  supabaseUrl?: string;
  /** Turnstile hosts are allowed only when NEXT_PUBLIC_TURNSTILE_SITE_KEY is set. */
  turnstile: boolean;
  dev: boolean;
};

export function buildCsp({ nonce, supabaseUrl, turnstile, dev }: CspOptions): string {
  const supabase = originOf(supabaseUrl);
  const sb = supabase ? [supabase] : [];
  const ts = turnstile ? [TURNSTILE_ORIGIN] : [];

  const directives: Record<string, string[]> = {
    'default-src': ["'self'"],
    // Hosts after 'strict-dynamic' are ignored by CSP3 browsers and act as the fallback for older ones.
    'script-src': ["'self'", `'nonce-${nonce}'`, "'strict-dynamic'", ...ts, ...(dev ? ["'unsafe-eval'"] : [])],
    'style-src': ["'self'", "'unsafe-inline'"],
    'img-src': ["'self'", 'data:', 'blob:', ...sb],
    'font-src': ["'self'", 'data:'],
    // Signed upload PUTs go straight to Storage; the dev server's HMR uses a websocket.
    'connect-src': ["'self'", ...sb, ...ts, ...(dev ? ['ws:', 'wss:'] : [])],
    // PDF previews (receipts, privacy notice) frame signed Storage URLs; the email-template
    // preview is a sandboxed srcdoc iframe; Turnstile renders in its own frame.
    'frame-src': ["'self'", 'blob:', ...sb, ...ts],
    'media-src': ["'self'", 'blob:', ...sb],
    'worker-src': ["'self'", 'blob:'],
    'manifest-src': ["'self'"],
    'object-src': ["'none'"],
    'base-uri': ["'self'"],
    'form-action': ["'self'"],
    'frame-ancestors': ["'none'"],
  };
  const parts = Object.entries(directives).map(([k, v]) => `${k} ${v.join(' ')}`);
  if (!dev) parts.push('upgrade-insecure-requests');
  return parts.join('; ');
}

/** 128-bit random nonce, base64 (Web Crypto — available in the Edge runtime). */
export function makeNonce(): string {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s);
}
