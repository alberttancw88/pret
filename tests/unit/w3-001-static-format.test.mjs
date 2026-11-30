// W3-001 (GATE 3 QA) — formatting rules over the source tree: dd/mm/yyyy, RM money, Asia/Kuala_Lumpur (FR-G-03, FR-G-04, US-ADMIN-023).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const ROOT = process.cwd();
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
const src = walk(path.join(ROOT, 'src')).filter((f) => /\.(ts|tsx)$/.test(f));
const rel = (f) => path.relative(ROOT, f);

test('no locale-default toLocaleString / toLocaleDateString (locale must be explicit)', () => {
  const bad = [];
  for (const f of src) for (const [i, l] of fs.readFileSync(f, 'utf8').split('\n').entries()) {
    if (/\/\/|\*/.test(l.trim().slice(0, 3))) continue;
    if (/toLocale(Date|Time)?String\(\s*\)/.test(l)) bad.push(`${rel(f)}:${i + 1}`);
  }
  assert.deepEqual(bad, []);
});

test('Intl.DateTimeFormat for dates pins timeZone Asia/Kuala_Lumpur', () => {
  const bad = [];
  for (const f of src) {
    const s = fs.readFileSync(f, 'utf8');
    for (const m of s.matchAll(/new Intl\.DateTimeFormat\([^)]*\)/g)) if (!/Asia\/Kuala_Lumpur/.test(m[0])) bad.push(`${rel(f)}: ${m[0].slice(0, 80)}`);
  }
  assert.deepEqual(bad, []);
});

// QA-D-04 (fixed in W3-002): MyDataExport uses the shared formatDateTime (dd/mm/yyyy HH:mm, Malaysia time).
test('date-times shown to users via toLocaleString pin Asia/Kuala_Lumpur', () => {
  const bad = [];
  for (const f of src) {
    for (const [i, l] of fs.readFileSync(f, 'utf8').split('\n').entries()) {
      // Date receivers only (new Date(…), *date*, *At, *time*) — number.toLocaleString('en-MY') is money/number formatting.
      if (/(new Date\([^)]*\)|\b\w*([dD]ate|At|[tT]ime)\w*)\.toLocale(Date|Time)?String\(/.test(l) && !/timeZone/.test(l)) bad.push(`${rel(f)}:${i + 1}`);
      if (/\.toLocale(Date|Time)String\(\s*'en-(GB|MY)'/.test(l) && !/timeZone/.test(l)) bad.push(`${rel(f)}:${i + 1}`);
    }
  }
  assert.deepEqual(bad, []);
});

// QA-D-05 (fixed in W3-002): the report export summary uses the shared formatMoney (src/server/actions/reports.ts).
test('money text built with a literal "RM" prefix is grouped and 2-dp (en-MY / shared formatter)', () => {
  const bad = [];
  for (const f of src) {
    for (const [i, l] of fs.readFileSync(f, 'utf8').split('\n').entries()) {
      // Mileage rates are RM x.xxx/km by design (3 dp, formatRatePerKm) — not a money amount.
      if (/`RM \$\{/.test(l) && !/toLocaleString\('en-MY'|formatMoney|money\(|fmtMoney|\/km`/.test(l)) bad.push(`${rel(f)}:${i + 1}`);
      if (/['"`]\$\s?\d|MYR\s?\$\{/.test(l)) bad.push(`${rel(f)}:${i + 1} non-RM currency`);
    }
  }
  assert.deepEqual(bad, []);
});

test('MUI date pickers display dd/MM/yyyy', () => {
  const bad = [];
  for (const f of src) {
    const s = fs.readFileSync(f, 'utf8');
    for (const m of s.matchAll(/<(DatePicker|DateTimePicker|DesktopDatePicker|MobileDatePicker)\b[^>]*>/g)) if (!/format=/.test(m[0]) && !/\.\.\./.test(m[0])) bad.push(`${rel(f)}: ${m[0].slice(0, 60)}`);
  }
  assert.deepEqual(bad, []);
});
