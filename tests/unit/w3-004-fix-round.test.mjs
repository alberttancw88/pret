// W3-004 — regression checks for the click-through fix round (CT-D-01 … CT-D-14). Static: no database, no browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const ROOT = process.cwd();
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
const read = (f) => fs.readFileSync(f, 'utf8');
const resolveModule = (spec) => {
  const base = path.join(ROOT, 'src', spec.replace(/^@\//, ''));
  return ['.tsx', '.ts', '/index.tsx', '/index.ts'].map((x) => base + x).find((f) => fs.existsSync(f));
};
const isClientModule = (f) => /^\s*['"]use client['"]/.test(read(f));

test('CT-D-01/02: no Server Component page or layout imports a value (non-component) from a "use client" module', () => {
  const offenders = [];
  for (const f of walk(path.join(ROOT, 'src/app')).filter((x) => /\/(page|layout)\.tsx$/.test(x))) {
    const src = read(f);
    if (isClientModule(f)) continue;
    for (const m of src.matchAll(/import\s+(?:\w+\s*,\s*)?\{([^}]*)\}\s+from\s+'(@\/components\/[^']+)'/g)) {
      const mod = resolveModule(m[2]);
      if (!mod || !isClientModule(mod)) continue;
      const names = m[1].split(',').map((s) => s.trim()).filter((s) => s && !s.startsWith('type '));
      // Components (PascalCase) become client references and are fine; constants / functions are not usable on the server.
      for (const n of names) if (!/^[A-Z][a-z]/.test(n.split(/\s+as\s+/)[0])) offenders.push(`${path.relative(ROOT, f)}: ${n} from ${m[2]}`);
    }
  }
  assert.deepEqual(offenders, []);
});

test('CT-D-03: deduction rows use lessDays (never "−0.0")', () => {
  for (const f of ['src/components/leave/Balances.tsx', 'src/components/leave/ApplyLeaveForm.tsx']) {
    assert.doesNotMatch(read(path.join(ROOT, f)), /`−\$\{formatDays\((?:c|balance)\.(?:taken|pending|thisApplication)\)\}`/, f);
  }
});

test('CT-D-05: the apply-leave preview re-runs when the reason is filled in', () => {
  const src = read(path.join(ROOT, 'src/components/leave/ApplyLeaveForm.tsx'));
  assert.match(src, /\}, \[ready, reasonGiven,/);
  assert.match(src, /COMPLETION_FIELDS = new Set\(\['reason'/);
});

test('CT-D-10: sick and hospitalisation leave never accrue month by month', () => {
  const sql = read(path.join(ROOT, 'supabase/migrations/20261208010219_w3_004_statutory_medical_no_accrual.sql'));
  assert.match(sql, /cat in \('sick','hospitalisation'\)[\s\S]*'full_pro_rated'/);
});

test('CT-D-10: team list and profile snapshot use the same balance function as the balance screens', () => {
  assert.doesNotMatch(read(path.join(ROOT, 'src/server/queries/leave.ts')), /select s\.employee_id, t\.code, s\.available from app\.leave_balance_summary/);
  assert.match(read(path.join(ROOT, 'src/server/queries/employees.ts')), /app\.leave_balance_view\(s\.employee_id, t\.id, s\.leave_year/);
});

test('CT-D-12: notification templates are Super Admin only (pages and queries)', () => {
  for (const f of ['src/app/(admin)/notifications/templates/page.tsx', 'src/app/(admin)/notifications/templates/[code]/page.tsx']) {
    assert.match(read(path.join(ROOT, f)), /requireUser\(\['SA'\]\)/, f);
  }
  const q = read(path.join(ROOT, 'src/server/queries/notifications.ts'));
  assert.match(q, /listNotificationTemplates[\s\S]{0,200}authorize\(\['SA'\]\)/);
  assert.match(q, /getNotificationTemplate[\s\S]{0,200}authorize\(\['SA'\]\)/);
});

test('CT-D-13: claim KPI money totals exclude withdrawn / rejected claims', () => {
  assert.match(read(path.join(ROOT, 'src/server/queries/claims.ts')), /sum\(c\.total_amount\) filter \(where c\.status in \('submitted','approved','disbursed'\)\)/);
});
