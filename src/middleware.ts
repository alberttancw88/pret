// Session refresh on every request except static assets (system-design §2). Server
// Components cannot write cookies, so without this a rotated Supabase refresh token
// would be lost. Authorisation and the idle timeout are enforced by requireUser.
//
// Also sets the per-request nonce-based Content-Security-Policy (M3 / QA-D-03, W3-002):
// the CSP goes on the REQUEST (Next.js reads the nonce from it while rendering and stamps
// its scripts) and on the RESPONSE (what the browser enforces). Static headers are in
// next.config.mjs.
import { NextResponse, type NextRequest } from 'next/server';
import { isR10Hidden } from '@/lib/r10-scope';
import { updateSession } from '@/server/auth/middleware-session';
import { buildCsp, makeNonce } from '@/app/_lib/csp';

export async function middleware(request: NextRequest) {
  const nonce = makeNonce();
  const csp = buildCsp({
    nonce,
    supabaseUrl: process.env.NEXT_PUBLIC_SUPABASE_URL,
    turnstile: Boolean(process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY),
    dev: process.env.NODE_ENV !== 'production',
  });
  // updateSession builds NextResponse.next({ request }), which forwards these request headers.
  request.headers.set('x-nonce', nonce);
  request.headers.set('Content-Security-Policy', csp);
  // D40: routes hidden in Release 1.0 answer 404 (the app's not-found page) for every role.
  if (isR10Hidden(request.nextUrl.pathname)) {
    const hidden = NextResponse.rewrite(new URL('/_r10-hidden', request.url), { request: { headers: request.headers } });
    hidden.headers.set('Content-Security-Policy', csp);
    return hidden;
  }
  const response = await updateSession(request);
  response.headers.set('Content-Security-Policy', csp);
  return response;
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico|brand/|.*\\.(?:svg|png|jpg|jpeg|gif|webp|ico|woff2?|txt)$).*)'],
};
