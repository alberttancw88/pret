'use client';

// Cloudflare Turnstile (H1, W3-002) on sign-in, forgot-password and accept-invite.
// Enabled only when NEXT_PUBLIC_TURNSTILE_SITE_KEY is set at build time; otherwise it renders
// nothing and the forms work exactly as before (no token sent). The token is passed to the
// Server Action, which forwards it to Supabase Auth as options.captchaToken.
// The script is injected from this (nonce-trusted) bundle, so the CSP's 'strict-dynamic'
// allows it; its host is added to the CSP only when the site key is set (src/app/_lib/csp.ts).
import * as React from 'react';
import Box from '@mui/material/Box';
import Typography from '@mui/material/Typography';

export const TURNSTILE_SITE_KEY = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY || '';
export const turnstileEnabled = TURNSTILE_SITE_KEY !== '';

const SCRIPT_SRC = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';

type TurnstileApi = {
  render: (el: HTMLElement, opts: Record<string, unknown>) => string;
  reset: (id?: string) => void;
  remove: (id?: string) => void;
};
declare global {
  interface Window {
    turnstile?: TurnstileApi;
  }
}

let scriptPromise: Promise<TurnstileApi> | null = null;
function loadTurnstile(): Promise<TurnstileApi> {
  if (window.turnstile) return Promise.resolve(window.turnstile);
  if (scriptPromise) return scriptPromise;
  scriptPromise = new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = SCRIPT_SRC;
    s.async = true;
    s.defer = true;
    s.onload = () => (window.turnstile ? resolve(window.turnstile) : reject(new Error('Turnstile did not load')));
    s.onerror = () => {
      scriptPromise = null;
      reject(new Error('Turnstile did not load'));
    };
    document.head.appendChild(s);
  });
  return scriptPromise;
}

export type TurnstileHandle = { reset: () => void };

/**
 * Renders the challenge and reports its token (null when expired / reset / failed).
 * Tokens are single-use: call `reset()` after every submit that reached the server.
 */
const Turnstile = React.forwardRef<TurnstileHandle, { action: 'login' | 'forgot_password' | 'accept_invite'; onToken: (token: string | null) => void }>(
  function Turnstile({ action, onToken }, ref) {
    const el = React.useRef<HTMLDivElement>(null);
    const widget = React.useRef<string | null>(null);
    const onTokenRef = React.useRef(onToken);
    onTokenRef.current = onToken;
    const [failed, setFailed] = React.useState(false);

    React.useImperativeHandle(ref, () => ({
      reset: () => {
        onTokenRef.current(null);
        if (widget.current && window.turnstile) window.turnstile.reset(widget.current);
      },
    }));

    React.useEffect(() => {
      if (!turnstileEnabled) return;
      let cancelled = false;
      loadTurnstile()
        .then((api) => {
          if (cancelled || !el.current) return;
          widget.current = api.render(el.current, {
            sitekey: TURNSTILE_SITE_KEY,
            action,
            theme: 'light',
            size: 'flexible',
            callback: (t: string) => onTokenRef.current(t),
            'expired-callback': () => onTokenRef.current(null),
            'error-callback': () => onTokenRef.current(null),
          });
        })
        .catch(() => !cancelled && setFailed(true));
      return () => {
        cancelled = true;
        if (widget.current && window.turnstile) window.turnstile.remove(widget.current);
        widget.current = null;
      };
    }, [action]);

    if (!turnstileEnabled) return null;
    return (
      <Box>
        <Box ref={el} sx={{ minHeight: 65 }} />
        {failed && (
          <Typography variant="body2" color="error" role="alert">
            The security check could not load. Check your connection and reload the page.
          </Typography>
        )}
      </Box>
    );
  },
);

export default Turnstile;
