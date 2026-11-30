// Security response headers (M3 / QA-D-03, W3-002). The Content-Security-Policy is per-request
// (nonce-based scripts) and is set in src/middleware.ts from src/app/_lib/csp.ts; the static
// headers below apply to every response, including static assets and downloads.
const securityHeaders = [
  // Clickjacking: never framed (the CSP also sends frame-ancestors 'none').
  { key: 'X-Frame-Options', value: 'DENY' },
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  // Receipts and MCs can be photographed in the browser, so the camera stays available to
  // PRET itself (self) — never to frames from other origins. Everything else is off.
  {
    key: 'Permissions-Policy',
    value: 'camera=(self), microphone=(), geolocation=(), payment=(), usb=(), serial=(), bluetooth=(), hid=(), magnetometer=(), gyroscope=(), accelerometer=(), browsing-topics=()',
  },
  // Browsers ignore HSTS over plain http (local dev); Vercel serves PRET over https only.
  { key: 'Strict-Transport-Security', value: 'max-age=63072000; includeSubDomains' },
  { key: 'Cross-Origin-Opener-Policy', value: 'same-origin' },
  { key: 'X-DNS-Prefetch-Control', value: 'off' },
];

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  modularizeImports: {
    '@mui/icons-material': {
      transform: '@mui/icons-material/{{member}}',
    },
  },
  experimental: {
    serverActions: {
      // Receipts, MCs and documents are uploaded via signed Storage URLs (ADR-0007);
      // Server Action bodies stay small.
      bodySizeLimit: '2mb',
    },
  },
  async headers() {
    return [{ source: '/:path*', headers: securityHeaders }];
  },
};

export default nextConfig;
