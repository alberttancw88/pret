// Unit / static tests — W3-002 GATE 3 fix round, backend items (H1, H2, M1, D37b, L1, QA-D-01, QA-D-05). Synthetic values only.
// The database behaviour is proven by supabase/tests/w3_002_role_matrix.sql; these pin the server code paths.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { registerHooks } from 'node:module';

registerHooks({
  resolve(specifier, context, next) {
    try {
      return next(specifier, context);
    } catch (e) {
      if (specifier.startsWith('.') && !/\.[cm]?[jt]s$/.test(specifier)) return next(`${specifier}.ts`, context);
      throw e;
    }
  },
});

const ROOT = process.cwd();
const read = (p) => fs.readFileSync(path.join(ROOT, p), 'utf8');
const authContract = await import('../../src/server/contracts/auth.ts');

// ---------------------------------------------------------------------------
// H1 — CAPTCHA token contract and wiring
// ---------------------------------------------------------------------------
test('captchaTokenSchema: optional; blank and null mean "no token"', () => {
  const s = authContract.captchaTokenSchema;
  assert.equal(s.parse(undefined), undefined);
  assert.equal(s.parse(null), undefined);
  assert.equal(s.parse('   '), undefined);
  assert.equal(s.parse('0.token-abc'), '0.token-abc');
  assert.equal(s.safeParse('x'.repeat(5000)).success, false);
  assert.equal(authContract.CAPTCHA_TOKEN_FIELD, 'captchaToken');
});

test('auth actions forward the CAPTCHA token to Supabase Auth and never count a CAPTCHA rejection as a failed password', () => {
  const s = read('src/server/actions/auth.ts');
  assert.match(s, /signInWithPassword\(\{ email, password, options: captchaToken \? \{ captchaToken \} : undefined \}\)/);
  assert.match(s, /resetPasswordForEmail\(email, \{ redirectTo: .*, captchaToken \}\)/);
  assert.match(s, /return signIn\(\{ email: invite\.login_email, password, captchaToken \}\)/);
  // the CAPTCHA check comes before the failure counter
  const i = s.indexOf('if (error && isCaptchaError(error)) return captchaFail();');
  const j = s.indexOf('const count = user.failed_login_count + 1;');
  assert.ok(i > 0 && j > i, 'captcha rejection handled before the failed-login counter');
  // required only when the site key is configured
  assert.equal((s.match(/if \(captchaConfigured\(\) && !captchaToken\) return captchaFail\(\);/g) ?? []).length, 3);
  assert.match(read('src/server/env.ts'), /turnstileSiteKey: \(\) => optional\('NEXT_PUBLIC_TURNSTILE_SITE_KEY'\)/);
});

test('a lock ends every open session of the account', () => {
  const s = read('src/server/actions/auth.ts');
  assert.match(s, /update app\.app_sessions set ended_at = now\(\), end_reason = 'locked'\s+where user_id = \$\{user\.id\}::uuid and ended_at is null/);
});

// ---------------------------------------------------------------------------
// H2 — restricted logins: the job path needs JOBS_DATABASE_URL; the SQL runner uses the admin URL
// ---------------------------------------------------------------------------
test('withJobTx explains a missing JOBS_DATABASE_URL instead of failing obscurely; runner prefers DATABASE_ADMIN_URL', () => {
  assert.match(read('src/server/db/index.ts'), /JOBS_DATABASE_URL must be set to the pret_jobs login/);
  assert.match(read('supabase/tests/run.cjs'), /process\.env\.DATABASE_ADMIN_URL \|\| process\.env\.DATABASE_URL/);
});

test('no migration sets a role password', () => {
  const dir = path.join(ROOT, 'supabase/migrations');
  for (const f of fs.readdirSync(dir)) {
    const sql = fs.readFileSync(path.join(dir, f), 'utf8').split('\n').filter((l) => !l.trim().startsWith('--')).join('\n');
    assert.doesNotMatch(sql, /\bpassword\s+'/i, f);
  }
});

// ---------------------------------------------------------------------------
// L1 — sessions write the access log through audit.log_access only
// ---------------------------------------------------------------------------
test('writeAccess uses audit.log_access (audit.write_access is database-only)', () => {
  const s = read('src/server/audit/index.ts');
  assert.match(s, /select audit\.log_access\(/);
  const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
  const bad = walk(path.join(ROOT, 'src')).filter((f) => /\.(ts|tsx)$/.test(f) && /select audit\.write_access\(/.test(fs.readFileSync(f, 'utf8')));
  assert.deepEqual(bad, []);
});

// ---------------------------------------------------------------------------
// M1 / D37a / D37b — own record
// ---------------------------------------------------------------------------
test('profile can-flags: no HR notes, HR-document edits or activity on one\'s own record; access log SA only', () => {
  const s = read('src/server/queries/employees.ts');
  assert.match(s, /addNote: !isOwn, viewHrNotes: !isOwn, editDocuments: !isOwn, viewActivity: !isOwn, viewAccessLog: isSa && !isOwn/);
  assert.match(s, /where source = 'audit' or app\.is_sa\(\)/);
});

test('HR-note and document actions refuse one\'s own record', () => {
  const s = read('src/server/actions/employees.ts');
  for (const fn of ['createHrNote', 'updateHrNote', 'updateDocument', 'setDocumentActive']) {
    const start = s.indexOf(`export async function ${fn}(`);
    assert.ok(start > 0, fn);
    const body = s.slice(start, s.indexOf('\nexport async function', start + 10));
    assert.match(body, /isOwn\(tx, [^)]+\)\) return fail\(OWN_HR\)/, fn);
  }
});

// ---------------------------------------------------------------------------
// QA-D-01 / QA-D-05
// ---------------------------------------------------------------------------
test('the MyKad is never written into socso_no', () => {
  const s = read('src/server/actions/employees.ts');
  assert.doesNotMatch(s, /socsoNo \?\? i\.mykad/);
  assert.doesNotMatch(s, /socsoNo \?\? \(await storedMykad/);
  assert.match(s, /socsoToStore\(tx, id, s\?\.socsoNo\)/);
  assert.doesNotMatch(read('supabase/seed/owner_employee.mjs'), /socso_no\) values/);
});

test('report export summary money uses the shared formatter (RM 1,234.56)', async () => {
  const s = read('src/server/actions/reports.ts');
  assert.match(s, /s\.format === 'money' \? formatMoney\(s\.value, \{ plain: true \}\)/);
  const { formatMoney } = await import('../../src/lib/format/money.ts');
  assert.equal(formatMoney('12345.6', { plain: true }), 'RM 12,345.60');
});
