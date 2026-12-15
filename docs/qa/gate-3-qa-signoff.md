# GATE 3 — QA sign-off, PRET Release 1.0

**Work item:** W3-001 · **Reviewer:** QA / Test Engineer · **Date:** 29/11/2026 · **Build:** v0.2.14 on pret-dev (`uylqqcuozlunyyytghgi`)
**Companions:** `test-plan.md` (traceability, gap register) · `click-through-checklist.md` (browser steps, pending)

## 1. Verdict: SHIP WITH CONDITIONS (to pret-dev sign-off and continued build), NOT for production use

The server side is in good shape: 658 of 659 SQL assertions and 150 of 150 runnable unit/static tests pass, RLS is enabled and forced on every table, the anon key reads nothing, and every Server Action and page carries a role guard. Leave and claims rules behave as specified in the database. But the browser layer has not been exercised at all (no QA browser), R1.0 Must-have migration screens are not built, three Should-have privacy screens are missing and linked from the nav, and one real data-protection defect exists. The conditions below must be met before this verdict can become a plain "ship".

This verdict covers QA only. Security's sign-off is separate (`docs/security/gate-3-security-review.md`).

## 2. Results

| Check | Result |
|---|---|
| `npm test` | **153 tests: 150 pass, 0 fail, 3 todo** (the 3 todo are known defects QA-D-03/04/05) |
| `npx tsc --noEmit` | clean (exit 0) |
| `npx next build` | **passes**. First attempt crashed with `uncaughtException ETIMEDOUT` during "Collecting page data" while the database was busy; the second, with nothing else running, completed. Treat as environmental, but watch for it on Vercel |
| SQL suite foundation | 85 pass, **1 fail** (E2, test brittleness, QA-T-01) |
| SQL suites W2-002, W2-003, W2-004, W2-005, W2-006, W2-007 | 91, 90, 130, 116, 73, 73 pass, 0 fail |
| New SQL catalog suite `w3_001_catalog_checks.sql` | 21 pass, **1 fail** (S19b, QA-D-01) |
| New live anon-key probe `tests/live/w3-001-anon-api.mjs` | 19 pass, 0 fail (Data API returns 503, storage and Auth admin refused, sign-up refused) |
| Browser click-through (EMP, MGR, ADM, SA at 1280 and 360 px) | **PENDING** — about 160 steps in `click-through-checklist.md` |

Total automated assertions run: 659 (SQL) + 22 (catalog) + 19 (live) + 153 (node) = 853, of which 3 fail or are expected-fail (E2, S19b) and 3 are todo.

## 3. Defects, ranked

### QA-D-01 — Medium — Plaintext MyKad copied into the plaintext `socso_no` column
- **Where:** `src/server/actions/employees.ts:198` — `${s?.socsoNo ?? i.mykad}` in the insert into `app.employee_statutory_profiles`.
- **Repro:** read-only query on pret-dev: `select count(*) from app.employee_statutory_profiles where socso_no ~ '^[0-9]{12}$'` returns 1 of 9 rows; automated as `w3_001_catalog_checks.sql` test S19b (FAIL).
- **Expected:** ADR-0003 and the PRD say MyKad is stored only as ciphertext (`nric_enc`) and shown masked; data-model line 649 says the default "is set by server" but that must not write the clear number to a plaintext column.
- **Actual:** when HR does not enter a SOCSO number at employee creation, the clear 12-digit MyKad is written to `socso_no`. It then appears in the Data completeness report, the payroll-input pack and CSV exports as a "SOCSO no.".
- **Fix:** store null (or a flag "same as MyKad") and resolve at display/export through the encrypted value; backfill existing rows (the one row found; do not inspect the value).

### QA-D-02 — Medium — Dead navigation links; three privacy screens and all imports not built
- **Where:** `src/components/shell/nav.ts` lines 258–262 (Imports), 298–300 and 311 (DSR, Breach, Retention).
- **Repro:** sign in as ADM, click Imports > Import data (`/admin/imports`) or Privacy & logs > Data-subject requests (`/privacy/dsr`); as SA also Breach & incidents and Retention. Checklist steps 3.47, 3.48, 4.15.
- **Expected:** every nav item opens a page (the W2-004 report already hid "Public holidays" until its page existed); screen inventory S-AC-09, S-AC-10, S-AC-11 and S-IM-01…04 exist for R1.0.
- **Actual:** the links 404 to the not-found page. Pages do not exist (`find src/app -name page.tsx`).
- **Fix:** hide the items until built (as was done for R1.1), or build them. Stories affected: US-ADMIN-016, 017, 018 (Should) and US-MIG-001…013 (Must, W2-008).

### QA-D-03 — Medium (known, accepted for dev) — No security response headers
- **Where:** `next.config.mjs` has no `headers()`; no CSP, X-Frame-Options, HSTS, nosniff, Referrer-Policy.
- **Repro:** `tests/unit/w3-001-static-access.test.mjs` last test (marked todo); `curl -I` the site.
- **Expected:** standard hardening headers on every response. **Actual:** none set by the app (Vercel adds HSTS on its own domain only).
- **Fix:** add a `headers()` block (CSP compatible with MUI/Emotion nonce, frame-ancestors none, nosniff, strict referrer, permissions policy) before production.

### QA-D-04 — Low — A date-time is shown in the browser's time zone
- **Where:** `src/components/portal/MyDataExport.tsx:128` — `new Date(r.requestedAt).toLocaleString('en-GB')` without `timeZone: 'Asia/Kuala_Lumpur'` (screen-reader label text).
- **Expected:** FR-G-04 / US-ADMIN-023: Malaysia time everywhere. **Actual:** device time zone; wrong for anyone outside KL. Test: `w3-001-static-format.test.mjs` (todo).
- **Fix:** pass `timeZone: 'Asia/Kuala_Lumpur'` or use the shared formatter.

### QA-D-05 — Low — Report export summary prints money without a thousands separator
- **Where:** `src/server/actions/reports.ts:91` — `` `RM ${s.value}` `` where `value` is a raw decimal string.
- **Repro:** export any report whose summary has a money total over RM 999.99 (Claims detail, Claims summary) to CSV/XLSX and read the header block.
- **Expected:** `RM 12,345.60` (US-ADMIN-023). **Actual:** `RM 12345.60`. Table cells use the formatter and are correct.
- **Fix:** format with the shared money formatter. Not yet confirmed in a downloaded file (code review plus test only).

### QA-T-01 — Test defect (not an app defect) — Foundation test E2 hard-codes a user count
- `supabase/tests/foundation_role_matrix.sql:183` expects the ADM to see exactly 6 users. pret-dev now holds real users and test logins, so the ADM sees 8 and the test FAILs. The RLS behaviour is right (the extra rows are employee users with no privileged role).
- **Fix (not mine to apply: existing suites must not be edited):** count only fixture users, e.g. `c_users = 6 + (select count(*) from non-fixture employee users)`, or filter by `email like '%@example.invalid'`.

## 3a. Click-through defects (07–08/12/2026)

Status: **all fixed in W3-004 (08/12/2026)** and retested on localhost as the test admin, except where noted.

| Id | Severity | Defect |
|---|---|---|
| CT-D-01 | High | `/my/holidays` HTTP 500 — server page imports a constant from a `'use client'` module |
| CT-D-02 | High | `/notifications` HTTP 500 — same cause |
| CT-D-05 | High | Apply-leave preview recalculates without the reason in its dependencies, so the preview goes stale |
| CT-D-10 | High | Leave balances disagree: `/team` shows AL 4.0 / SL 14.0 (ledger); `/team/balances` and apply-on-behalf show AL 3.0 / SL 13.0–13.5 / HL 56.5 (earned-to-date). Policy question: should SL/HL accrue monthly at all? |
| CT-D-04 | Medium | AL "available" shows three different figures across employee screens |
| CT-D-09 | Medium | Change-request page shows raw codes, a UUID and "(new)" labels; employee pickers show raw status codes |
| CT-D-13 | Medium | Claim KPI totals include Withdrawn and Rejected claims |
| CT-D-12 | Low | `/notifications/templates` visible to ADM (spec S-AC-13 / F-NTF-05: SA only); N-06 and N-14 listed twice |
| CT-D-14 | Low | `/leave/ledger` route missing (404) |
| CT-D-03 | Low | "Taken −0.0" negative zero on balance cards |
| CT-D-06 | Low | "Waiting for Waiting for" duplicated text |
| CT-D-07 | Low | Validation banner shown before the user submits |
| CT-D-08 | Low | Lockout text says 30 minutes; setting is 10 |
| CT-D-11 | Test data | Seed claim receipts have no storage objects, so they cannot be opened |
| CT-D-15 | High | Claim line form refuses to save a line older than 60 days, so the late-submission override (F-CLM-21) can never be used — **found and fixed 14/12 (W3-005)** |
| CT-D-16 | Low | On-behalf claim form shows raw status "on_probation" — **fixed W3-005** |
| CT-D-17 | Low | On-behalf submit dialog says "goes to your manager" — **fixed W3-005** |
| CT-D-18 | Low | Leave balances: As-at box blank when defaulted; CSV name has the date twice — **fixed W3-005** |
| CT-D-19 | Medium | Access log: a MyKad reveal entry did not name the employee and could not be found by employee no. — **fixed W3-006** |
| CT-D-20 | Low | Template preview: sample subject not event-specific — **closed, screen hidden by D40** |
| CT-D-21 | Low | On-behalf claim whose approver also prepared it (CL-2026-00008) said "Waiting for Sample Employee One or any Admin", but the preparer can never decide it — **fixed 15/12**: now "Any Admin other than {preparer} (who prepared it), or a Super Admin"; ordinary claims unchanged; retested on localhost |

Observations: stale "Claims arrive with W2-005" text; "Approve 1 selected claims"; "End now" on a not-yet-started delegation; save-bands confirmation shown before the statutory refusal; two tabs named "Release 1.1" (accessibility); ADM who applied on behalf is offered "Approve as Admin (override)" — allowed by Albert (D39, 08/12/2026); `/users/new?type=external` loads though the option is disabled; "PH calendar 2027 Not started" despite draft holidays; GL accounts are "TBC-…" placeholders; no email provider configured (33 notifications queued).

## 4. Observations that are not defects

- **MFA is off on pret-dev (D32).** Every suite pins MFA on for its own transaction, which is why the rules pass, but the deployed behaviour was not observed. Production must have `mfa_required_privileged = true`; checklist 4.12, 4.16.
- **Leaked-password protection unavailable on the free tier (D27)** and **1-hour token (D28)**: accepted; not re-tested.
- **Email is not configured (D36).** No notification email was or could be tested; the in-app notifications and outbox rows are covered by the W2-007 suite. Password reset by email cannot be tested end to end.
- **Plaintext in HR-only tables:** `passport_no`, `epf_no`, `socso_no`, `income_tax_no` are plaintext by design (ADR-0003 encrypts MyKad and bank/ASNB/HLB numbers only). Confirm that this is acceptable to Albert for PDPA; Security should rule on it.
- **Tests that are only as strong as their fixtures:** the SQL suites run as the `authenticated` role with forged JWT claims inside a transaction, which proves RLS and functions but not the Supabase Auth to Next.js session path. That path is covered only by the click-through.
- The static scan found 5 pages without a guard call; all are expected (sign-in pages, the `[...missing]` catch-all, and the dev gallery that returns 404 in production).

## 5. Conditions for a plain "ship"

Must:
1. The Delivery Lead runs the click-through (EMP/MGR/ADM) and Albert runs the SA steps (4.x); all access-denial steps (1.53–1.59, 2.8, 2.9, 2.22, 3.43, 3.46, 3.47) must pass; no Fail of severity High.
2. QA-D-01 fixed and the existing row backfilled.
3. QA-D-02: hide or build the dead links before any user other than Albert is invited.
4. Before production: MFA on for ADM/SA (D32 reversed) and re-run the foundation suite with the real settings; QA-D-03 headers added; the 2-factor path clicked through.
5. W2-008 (imports) built and tested before migration cut-over; US-MIG Musts are R1.0 scope.

Should:
6. Fix QA-D-04, QA-D-05, QA-T-01.
7. Decide whether US-ADMIN-016, 017, 018 (retention/anonymisation, breach readiness, DSR log) are built for R1.0 or moved by decision.
8. Add `tests/unit/w3-001-*.test.mjs` and the catalog suite to the standing check run (`npm test` already includes the first; add the SQL catalog suite to the suite runner list).

## 6. Residual risk

- All UI rendering, responsive layout, forms, file upload and camera capture, keyboard focus and the Supabase session path are untested by automation.
- Every story marked C or A+C in `test-plan.md`; until the checklist is run their status is "not verified".
- Field-level conformance of each built screen to the wireframes (the Direct Order GATE 3 lesson) has not been measured; the gap register is route-level. Checklist steps 3.3, 3.5, 3.39, 3.53 and 3.54 are where the Delivery Lead should compare against `docs/design/ux/wireframes-*.md`.

## 7. Click-through results

| Role | Run by | Date | Pass | Fail | Notes |
|---|---|---|---|---|---|
| EMP SMP-04 | Delivery Lead | 07/12/2026 | 56 | 2 | 1 N/A, 2 not run. `/my/holidays` and `/notifications` return HTTP 500 |
| MGR SMP-03 | Delivery Lead | 07/12/2026 | 18 | 1 | 3 partial (no receipt files in seed; single-item bulk; empty queue). Balances disagree between screens |
| ADM SMP-01 | Delivery Lead | 08/12/2026 | 37 | 2 | +2 known (QA-D-02), 2 partial, 12 not run |
| Cross-role (§5) | Delivery Lead | 08/12/2026 | 2 | 0 | 2 partial, 2 not run |
| Remaining steps | Delivery Lead | 14/12/2026 | 14 | 1 | 1.6, 1.27, 3.4, 3.7, 3.13, 3.14, 3.18, 3.28, 3.42, 3.54, 3.55, 5.3, 5.5 pass; 3.29 failed (CT-D-15), fixed and passed; 3.37 partial; 3.49 left for Albert |
| SA | Albert + Delivery Lead | 14–15/12/2026 | | | Section 4 run; 4.2 found CT-D-19 (fixed W3-006); 4.6, 4.7, 4.9 PASS 15/12; removed/dropped steps per D40 |

Click-through verdict (07–08/12): **not yet shippable** — four High defects (CT-D-01, 02, 05, 10).
**Update 08/12/2026:** all 14 defects fixed in W3-004 and retested as ADM on localhost (v0.2.16 + fixes, production build). **Retest 14/12/2026 (v0.2.17, production build on localhost):** EMP SMP-04 — 0.7 `/notifications` PASS (4 rows), 1.7 `/my/holidays` PASS, Home and My balances agree (AL 9.5 available, SL 14.0), admin URLs still 404; MGR SMP-03 — 2.6 PASS (`/team` and `/team/balances` both AL 3.5 / SL 14.0 for SMP-05; Entitled to date − Taken − Pending = Available), LV-2026-00005 trail "Waiting for Any Admin" (no duplicate), 2.14 PASS (receipt viewer opens the synthetic receipt). Super Admin steps (section 4) and the CT-D-12 Template column remain with Albert.
**Update 14/12/2026:** the steps not run earlier were run (see table). One new High defect, CT-D-15 (late-claim override unreachable), and three Low ones (CT-D-16–18) were found and fixed in W3-005 and retested on localhost. Left for Albert: section 4 (SA), 3.49 (publish the real privacy notice), and the 3.37 recount check once the 2026 calendar is published.

## 8. Files delivered by QA

- `docs/qa/test-plan.md`, `docs/qa/click-through-checklist.md`, `docs/qa/gate-3-qa-signoff.md`
- `tests/unit/w3-001-static-access.test.mjs`, `tests/unit/w3-001-static-format.test.mjs` (run by `npm test`)
- `tests/live/w3-001-anon-api.mjs` (manual: `node --env-file=.env.local tests/live/w3-001-anon-api.mjs`)
- `supabase/tests/w3_001_catalog_checks.sql` (runner as in the brief)

**Update 15/12/2026 — GATE 3 decision:** Albert approved GATE 3 for Release 1.0 ("gate 3: ok"), on v0.2.20. 3.49 (publish the real privacy notice) skipped by Albert; 3.37 (holiday recount check) deferred until the calendar is published. Open before inviting real users: remove the QA logins and the dummy external admin `qa-external-4-9@example.invalid`; claim CL-2026-00008 (synthetic, SMP-08) waits for an Admin other than its preparer SMP-01, or a Super Admin.
