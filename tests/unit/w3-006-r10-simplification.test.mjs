// W3-006 — Release 1.0 simplification (D40) and CT-D-19. Static: no database, no browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const read = (f) => fs.readFileSync(f, 'utf8');
const scope = read('src/lib/r10-scope.ts');

const HIDDEN = [
  '/my/leave/credits', '/leave/credits', '/approvals/credits', '/leave/delegations', '/leave/overrides',
  '/leave/setup/workflows', '/claims/bulk', '/claims/late-overrides', '/employees/bulk-update',
  '/organisation/cost-centres', '/organisation/groups', '/organisation/grades', '/organisation/locations',
  '/org-chart', '/notifications/templates', '/audit/access-review', '/reports/replacement-leave',
];

test('D40: every approved hidden screen is in the R1.0 hidden-route list', () => {
  assert.match(scope, /export const R10_SIMPLIFIED: boolean = true;/);
  for (const r of HIDDEN) assert.ok(scope.includes(`'${r}'`), `missing ${r}`);
});

test('D40: core screens are NOT hidden', () => {
  for (const r of ['/my/leave', '/my/claims', '/employees', '/leave/applications', '/claims', '/claims/batches',
    '/organisation/departments', '/organisation/positions', '/audit', '/users', '/settings']) {
    assert.ok(!scope.includes(`'${r}'`), `${r} must stay`);
  }
});

test('D40: hidden routes are refused by middleware and dropped from the nav and report catalogue', () => {
  assert.match(read('src/middleware.ts'), /if \(isR10Hidden\(request\.nextUrl\.pathname\)\)/);
  assert.match(read('src/components/shell/nav.ts'), /!isR10Hidden\(c\.href\)/);
  assert.match(read('src/server/queries/reports.ts'), /\.filter\(\(d\) => !isR10Hidden\(d\.path\)\)/);
});

test('D40: Server Actions of hidden screens refuse', () => {
  const guarded = {
    'src/server/actions/leave.ts': ['requestReplacementCredit', 'batchApplyCredits', 'saveOverride', 'saveWorkflow'],
    'src/server/actions/approvals.ts': ['saveDelegation', 'saveMyDelegation', 'reassignPendingItems'],
    'src/server/actions/claims.ts': ['submitBulkClaims'],
    'src/server/actions/employees.ts': ['commitBulkUpdate'],
    'src/server/actions/org.ts': ['createGrade', 'createLocation', 'createCostCentre', 'createEmployeeGroup'],
    'src/server/actions/notifications.ts': ['saveNotificationTemplate'],
    'src/server/actions/users.ts': ['markAccessReviewed'],
  };
  for (const [file, fns] of Object.entries(guarded)) {
    const src = read(file);
    for (const fn of fns) {
      assert.match(src, new RegExp(`export async function ${fn}\\([^\\n]*\\{\\n  if \\(R10_SIMPLIFIED\\) return r10Hidden\\(\\);`), `${file} ${fn}`);
    }
  }
});

test('D40: the late override stays available from the claim itself', () => {
  const src = read('src/server/actions/claims.ts');
  assert.doesNotMatch(src, /export async function applyLateOverride\([^\n]*\{\n  if \(R10_SIMPLIFIED\)/);
  const view = read('src/components/claims/ClaimView.tsx');
  assert.match(view, /setDlg\(\{ kind: 'late' \}\)/);
  assert.match(view, /<NewOverrideDialog initial=/);
  assert.doesNotMatch(view, /\/claims\/late-overrides\?new=1/);
});

test('D40: Super Admin batch approval stays off and its switch is hidden', () => {
  assert.match(read('src/server/actions/org.ts'), /if \(R10_SIMPLIFIED && key === 'saBatchApprovalRequired'\) continue;/);
  assert.match(read('src/server/actions/claims.ts'), /d\.saBatchApprovalRequired !== undefined && !R10_SIMPLIFIED/);
  assert.match(read('src/components/org/SystemSettings.tsx'), /\{!R10_SIMPLIFIED && \(/);
  assert.match(read('src/components/claims/Setup.tsx'), /\{!R10_SIMPLIFIED && <SwitchInput/);
});

test('D40: quick links to hidden screens are gone (home tile, Credits tab, delegation tab, credits inbox tab)', () => {
  assert.match(read('src/components/dashboard/EmployeeHome.tsx'), /\{!R10_SIMPLIFIED && \(\s*<Grid size=\{6\}>\s*<QuickActionTile href="\/my\/leave\/credits\/new"/);
  assert.match(read('src/components/leave/MyLeave.tsx'), /\{!R10_SIMPLIFIED && <Tab value="credits"/);
  assert.match(read('src/server/queries/portal.ts'), /const delegation = !R10_SIMPLIFIED &&/);
  assert.match(read('src/app/(portal)/approvals/page.tsx'), /!\(R10_SIMPLIFIED && t === 'credits'\)/);
});

test('CT-D-19: access-log entries about an employee carry the employee no. (new rows and older rows)', () => {
  assert.match(read('src/server/audit/index.ts'), /e\.entityType === 'employee' && e\.entityId/);
  const q = read('src/server/queries/audit.ts');
  assert.equal((q.match(/coalesce\(l\.entity_ref, case when l\.entity_type = 'employee' then \(select e\.employee_no/g) ?? []).length, 2);
});

test('CT-D-21: an on-behalf claim whose approver is also its preparer does not name the preparer as the approver', () => {
  const q = read('src/server/queries/claims.ts');
  assert.match(q, /x\.assignee_user_id && x\.assignee_user_id === x\.subject_prepared_by\s*\?\s*`Any Admin other than/);
});
