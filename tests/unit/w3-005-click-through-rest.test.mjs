// W3-005 — regression checks for defects found running the remaining click-through steps (CT-D-15 … CT-D-18).
// Static: no database, no browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const read = (f) => fs.readFileSync(f, 'utf8');

test('CT-D-15: a claim line older than the submission deadline can be saved (blocked only on submit, so the late override is reachable)', () => {
  const src = read('src/components/claims/LineEditor.tsx');
  // The save handler must not block on every failed deadline check …
  assert.doesNotMatch(src, /if \(l\.check && !l\.check\.deadline\.ok && !l\.check\.deadline\.lateOverride\) e\.transactionDate/);
  // … only on date problems that are not "older than the deadline" (future date, after last working day).
  assert.match(src, /lateNoOverride = deadlineFail && !!l\.transactionDate && l\.transactionDate < form\.earliestTransactionDate/);
  assert.match(src, /if \(dateBlock\) e\.transactionDate = dateBlock;/);
  assert.match(src, /can only be submitted after an Admin applies a late-submission override/);
});

test('CT-D-15: the server still blocks a late line on submit unless an override exists', () => {
  const sqlSrc = read('supabase/migrations/20261122015739_w2_005_claims_engine.sql');
  assert.match(sqlSrc, /'deadline', 'transactionDate', 'block',\s*'Older than '/);
});

test('CT-D-16: the on-behalf claim form shows the employment status label, not the raw code', () => {
  const src = read('src/components/claims/ClaimForm.tsx');
  assert.doesNotMatch(src, /\$\{form\.employee\.status\}/);
  assert.match(src, /statusText\(form\.employee\.status\)/);
});

test('CT-D-17: the on-behalf submit dialog does not say "your manager"', () => {
  const dlg = read('src/components/claims/OwnClaimDialogs.tsx');
  assert.match(dlg, /onBehalf\s*\?\s*"The claim goes to the employee's manager/);
  assert.match(read('src/components/claims/ClaimForm.tsx'), /onBehalf=\{mode === 'behalf'\}/);
});

test('CT-D-18: leave balances show the default as-at date and the CSV name is not doubled', () => {
  assert.match(read('src/components/leave/BalancesList.tsx'), /value=\{d\.asAt \|\| data\?\.asAt \|\| ''\}/);
  assert.match(read('src/server/actions/leave.ts'), /csvFile\(`leave-balances-as-at-/);
});
