# GATE 3 (Ship) — Release 1.0 review pack

**Prepared by:** Delivery Lead · **Date:** 29/11/2026 · **Build reviewed:** v0.2.14 on `pret-dev` · **Approver:** Albert
**Sources:** `docs/qa/gate-3-qa-signoff.md`, `docs/qa/test-plan.md`, `docs/qa/click-through-checklist.md`, `docs/security/gate-3-security-review.md`.

## 1. Verdicts
| Reviewer | Verdict |
|---|---|
| QA | **Ship with conditions** (pret-dev and continued build only, not production) |
| Security | **Ship with conditions** — no real employee data until the "before real data" items are closed |

**Delivery Lead recommendation:** do **not** pass GATE 3 yet. Run one fix round (**W3-002**) for the items in §3, then the browser click-through (§4), then return for approval.

## 2. What is solid
- 659 database role-matrix tests (7 suites) + new catalog suite pass; RLS enabled **and forced** on all 106 tables; no policy open to anon/public; every SECURITY DEFINER function pins `search_path`; managers get **zero** rows of reportees' MyKad/bank/religion/family/statutory data; audit tables immutable for every role; Data API serves nothing; sign-ups off; **no secrets in git history**.
- Every Server Action and page calls a role guard (new static test); `npm test` 150 pass / 0 fail / 3 todo; `tsc` and `next build` clean.

## 3. Proposed fix round W3-002 (needs Albert's OK)
| # | Finding | Severity | Fix |
|---|---|---|---|
| 1 | **QA-D-01** MyKad copied into the unencrypted `socso_no` when SOCSO is left blank (incl. the owner-record script — the 1 affected row is the Super Admin's) | Medium (data protection) | Store null and resolve SOCSO from the encrypted MyKad; backfill the affected row |
| 2 | **H1** Lockout bypass — password attempts directly against Supabase Auth; locked accounts still work | High | Enable Supabase Auth CAPTCHA (free) on login/reset/invite; treat `locked_until` as inactive on every request |
| 3 | **H2** App connects as `postgres` (can bypass RLS) | High | Create restricted login roles `pret_app` / `pret_jobs`; switch `DATABASE_URL` (Albert updates it in Vercel) |
| 4 | **M1** An Admin can read/write HR notes and HR-only documents about **themselves** | Medium | Own-record checks in DB + actions (needs decision D-a) |
| 5 | **M2** Audit day-seal and purge jobs not scheduled | Medium | Schedule them; back-seal history |
| 6 | **M3 / QA-D-03** Security headers missing | Medium | CSP, frame-ancestors, X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy; hide `x-powered-by` |
| 7 | **QA-D-02** Dead nav links (imports, privacy DSR/incidents/retention) → 404 | Medium | Hide until built |
| 8 | **QA-D-04/05** time zone on data-export date; report summary money without thousands separator | Low | Fix formatting |
| 9 | **QA-T-01** foundation test counts real users | Test | Count fixture users only |
| 10 | **L1/L2** `audit.write_access` callable by any session; helper functions reveal small facts | Low | Narrow grants / caller checks |
| 11 | **L7** `npm audit` advisories (postcss via next, uuid via exceljs) | Low | Update where safe |

## 4. Browser click-through (after the fix round)
~160 steps in `docs/qa/click-through-checklist.md`: Employee (SMP-04), Manager (SMP-03), Admin (SMP-01) run by the Delivery Lead on localhost with the synthetic QA logins; **Super Admin steps (4.x) need Albert**.

## 5. Decisions needed from Albert
- **D-a (M1):** an Admin must not see/edit HR notes and HR-only documents about themselves — *proposed: yes, block (another Admin/SA handles them)*.
- **D-b (I1):** Admins currently see access-log rows on an employee's activity tab; PRD §3 says access logs are SA-only — *proposed: SA-only*.
- **D-c (M6 / QA cond. 6):** privacy admin screens F-ADM-16/17/18 (retention, breach extract, data-subject request log) — *proposed: build before production (W3-003); until then keep a manual register*.
- **D-d (H2):** Albert will update `DATABASE_URL` in Vercel to the new restricted role after the fix round (Delivery Lead provides the value in `private/`).

## 6. Before production (not blocking pret-dev) — from the security checklist
MFA back on for Admin/SA (D19/D32) and timeouts/lockout restored; remove QA logins; PRET's own backup built and a restore tested (M5); fresh production encryption keys + escrow test; email configured and N-52 fixed; privacy notice (Malay + English) published; processor contract with the outsourced Admin's firm; breach runbook; W2-008 Kakitangan import built and tested; Supabase Auth hardening (password policy, reset-link lifetime, redirect list); second Super Admin before R1.1 (D22).
