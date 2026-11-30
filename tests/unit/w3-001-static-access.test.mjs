// W3-001 (GATE 3 QA) — static access-control checks over the source tree. No database, no browser.
// "A hidden nav item is not access control": every Server Action and every page must call a role guard itself.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const ROOT = process.cwd();
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
const read = (f) => fs.readFileSync(f, 'utf8');

// Guards that call requireUser(roles) internally (src/server/lib/action-helpers.ts: authorize / runAction; claims.ts: act; org.ts: setActive, saveSettings)
const GUARD = /\b(runAction|act|authorize|requireUser|setActive|saveSettings)\s*\(/;
// Actions that are intentionally callable before / without a role (sign-in flow). Anything new here must be reviewed.
const PUBLIC_ACTIONS = new Set(['signIn', 'enrollMfa', 'verifyMfa', 'acceptInvite', 'requestPasswordReset', 'completePasswordReset', 'signOut', 'keepAlive']);

function actionsOf(file) {
  const src = read(file);
  const parts = src.split(/\nexport async function /).slice(1);
  return parts.map((p) => ({ name: p.match(/^(\w+)/)[1], body: p.split(/\nexport /)[0] }));
}

test('every exported Server Action calls a role guard (directly or through one delegate)', () => {
  const dir = path.join(ROOT, 'src/server/actions');
  const bad = [];
  let total = 0;
  for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.ts'))) {
    const acts = actionsOf(path.join(dir, f));
    const byName = new Map(acts.map((a) => [a.name, a]));
    for (const a of acts) {
      total += 1;
      if (f === 'auth.ts' && PUBLIC_ACTIONS.has(a.name)) continue;
      if (GUARD.test(a.body)) continue;
      const hop = a.body.match(/return (\w+)\(/)?.[1];
      if (hop && byName.has(hop) && GUARD.test(byName.get(hop).body)) continue;
      bad.push(`${f}:${a.name}`);
    }
  }
  assert.ok(total > 250, `expected 250+ actions, found ${total}`);
  assert.deepEqual(bad, []);
});

test('auth.ts: only the documented sign-in-flow actions are unguarded', () => {
  const acts = actionsOf(path.join(ROOT, 'src/server/actions/auth.ts'));
  const unguarded = acts.filter((a) => !GUARD.test(a.body)).map((a) => a.name).sort();
  assert.deepEqual(unguarded, [...PUBLIC_ACTIONS].filter((n) => unguarded.includes(n)).sort());
  for (const n of unguarded) assert.ok(PUBLIC_ACTIONS.has(n), `${n} is unguarded and not on the public list`);
});

test('admin-only action files never open to EMP: org.ts and users.ts guards exclude EMP', () => {
  for (const f of ['org.ts', 'users.ts']) {
    const src = read(path.join(ROOT, 'src/server/actions', f));
    // role-array constants declared at the top of the file
    const decls = [...src.matchAll(/const (\w+)\s*(?::\s*Role\[\])?\s*=\s*\[([^\]]*)\]/g)];
    for (const [, name, list] of decls) {
      if (/^(ADMIN|SA|ADM|ADMINS?)$/.test(name)) assert.ok(!/EMP|MGR/.test(list), `${f}: ${name} must not include EMP/MGR (${list})`);
    }
    // inline arrays passed to runAction/act
    for (const m of src.matchAll(/\b(?:runAction|act)\(\s*(\[[^\]]*\])/g)) assert.ok(!/'EMP'/.test(m[1]), `${f}: inline role list includes EMP: ${m[1]}`);
  }
});

test('every page route calls a guard (requireUser / requirePage / redirect) except sign-in pages, the catch-all and the dev gallery', () => {
  const pages = walk(path.join(ROOT, 'src/app')).filter((f) => f.endsWith(`${path.sep}page.tsx`));
  const OPEN = [/\(auth\)/, /\[\.\.\.missing\]/, /src\/app\/dev\//.source.replace(/\//g, '[\\\\/]') && /app[\\/]dev[\\/]/];
  const bad = [];
  for (const f of pages) {
    if (OPEN.some((re) => re.test(f))) continue;
    if (!/requireUser|requirePage|requireRole|authorize|getCurrentUser|redirect\(/.test(read(f))) bad.push(path.relative(ROOT, f));
  }
  assert.ok(pages.length > 100);
  assert.deepEqual(bad, []);
});

test('(auth) pages that are not sign-in forms (accept-invite, forgot, reset) carry no data reads', () => {
  for (const p of ['accept-invite', 'forgot-password', 'reset-password']) {
    const src = read(path.join(ROOT, 'src/app/(auth)', p, 'page.tsx'));
    assert.ok(!/withUserTx|from '@\/server\/queries/.test(src), `${p} must not read application data`);
  }
});

test('dev component gallery is closed in production', () => {
  const src = read(path.join(ROOT, 'src/app/dev/components/page.tsx'));
  assert.match(src, /NODE_ENV === 'production'\) notFound\(\)/);
});

test('the service-role key is never referenced from client or shared code', () => {
  const offenders = [];
  for (const f of walk(path.join(ROOT, 'src')).filter((x) => /\.(ts|tsx)$/.test(x))) {
    const s = read(f);
    if (/SERVICE_ROLE|service_role/.test(s) && !/src[\\/]server[\\/]/.test(f)) offenders.push(path.relative(ROOT, f));
    if (/^['"]use client['"]/m.test(s) && /process\.env\.(DATABASE_URL|[A-Z_]*SERVICE|[A-Z_]*SECRET|FIELD_ENCRYPTION)/.test(s)) offenders.push(path.relative(ROOT, f));
  }
  assert.deepEqual(offenders, []);
});

// The Turnstile SITE key is public by design (it is rendered in the page); its secret key is set in Supabase Auth only.
test('no NEXT_PUBLIC variable carries a secret', () => {
  const bad = [];
  for (const f of walk(path.join(ROOT, 'src')).filter((x) => /\.(ts|tsx)$/.test(x))) {
    for (const m of read(f).matchAll(/NEXT_PUBLIC_[A-Z0-9_]+/g)) if (/SECRET|SERVICE|PRIVATE|PASSWORD|KEY(?!_URL)/.test(m[0]) && !/ANON_KEY|PUBLISHABLE|^NEXT_PUBLIC_TURNSTILE_SITE_KEY$/.test(m[0])) bad.push(`${path.relative(ROOT, f)}:${m[0]}`);
  }
  assert.deepEqual(bad, []);
});

test('cron route rejects calls without the shared secret', () => {
  const f = walk(path.join(ROOT, 'src/app/api/cron')).find((x) => /route\.ts$/.test(x));
  const s = read(f);
  assert.match(s, /CRON_SECRET/);
  assert.match(s, /401|403|Unauthorized/i);
});

// QA-D-03 / M3 (fixed in W3-002): static headers in next.config.mjs; per-request nonce CSP in
// src/app/_lib/csp.ts, applied by src/middleware.ts.
test('next.config.mjs sets security headers (X-Frame-Options, HSTS, nosniff, Referrer-Policy, Permissions-Policy) and hides x-powered-by', () => {
  const s = read(path.join(ROOT, 'next.config.mjs'));
  for (const h of ['X-Frame-Options', 'Strict-Transport-Security', 'X-Content-Type-Options', 'Referrer-Policy', 'Permissions-Policy']) assert.match(s, new RegExp(`key: '${h}'`));
  assert.match(s, /'X-Frame-Options', value: 'DENY'/);
  assert.match(s, /'X-Content-Type-Options', value: 'nosniff'/);
  assert.match(s, /'Referrer-Policy', value: 'strict-origin-when-cross-origin'/);
  assert.match(s, /camera=\(self\)/);
  assert.match(s, /poweredByHeader:\s*false/);
  assert.match(s, /async headers\(\)/);
});

test('Content-Security-Policy is set per request with a nonce, frame-ancestors none and no unsafe-inline scripts', async () => {
  const mw = read(path.join(ROOT, 'src/middleware.ts'));
  assert.match(mw, /response\.headers\.set\('Content-Security-Policy', csp\)/);
  assert.match(mw, /request\.headers\.set\('Content-Security-Policy', csp\)/);
  // Load the builder (plain TS with no type-only syntax at runtime) by stripping annotations.
  const ts = await import('typescript');
  const src = read(path.join(ROOT, 'src/app/_lib/csp.ts'));
  const js = ts.default.transpileModule(src, { compilerOptions: { module: ts.default.ModuleKind.ESNext, target: ts.default.ScriptTarget.ES2022 } }).outputText;
  const { buildCsp } = await import(`data:text/javascript;base64,${Buffer.from(js).toString('base64')}`);
  const dir = (csp, name) => (csp.split('; ').find((d) => d.startsWith(name + ' ')) ?? '').split(' ').slice(1);

  const prod = buildCsp({ nonce: 'abc', supabaseUrl: 'https://example-ref.supabase.co/', turnstile: false, dev: false });
  assert.deepEqual(dir(prod, 'frame-ancestors'), ["'none'"]);
  assert.deepEqual(dir(prod, 'object-src'), ["'none'"]);
  assert.ok(dir(prod, 'script-src').includes("'nonce-abc'"));
  assert.ok(!dir(prod, 'script-src').includes("'unsafe-inline'"));
  assert.ok(!dir(prod, 'script-src').includes("'unsafe-eval'"));
  assert.ok(dir(prod, 'img-src').includes('https://example-ref.supabase.co'));
  assert.ok(dir(prod, 'connect-src').includes('https://example-ref.supabase.co'));
  assert.ok(dir(prod, 'frame-src').includes('https://example-ref.supabase.co'));
  assert.ok(!prod.includes('challenges.cloudflare.com'), 'Turnstile hosts only when enabled');
  assert.match(prod, /upgrade-insecure-requests/);

  const withTs = buildCsp({ nonce: 'abc', supabaseUrl: 'https://example-ref.supabase.co', turnstile: true, dev: false });
  assert.ok(dir(withTs, 'script-src').includes('https://challenges.cloudflare.com'));
  assert.ok(dir(withTs, 'frame-src').includes('https://challenges.cloudflare.com'));

  const dev = buildCsp({ nonce: 'abc', turnstile: false, dev: true });
  assert.ok(dir(dev, 'script-src').includes("'unsafe-eval'"), 'dev only: React refresh');
  assert.ok(!dev.includes('upgrade-insecure-requests'));
});
