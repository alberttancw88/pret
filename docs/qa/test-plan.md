# PRET R1.0 — Test plan and traceability (GATE 3)

**Work item:** W3-001 · **Author:** QA · **Build under test:** v0.2.14 (pret-dev, ref `uylqqcuozlunyyytghgi`) · **Run date:** 29/11/2026
**Scope:** all R1.0 stories in `docs/product/user-stories.md` (M1 EMP, M2 LEAVE, M3 CLAIM, M4 PORTAL, M5 ORG, M6 ADMIN, REPORT, NOTIF; MIG for completeness). R1.1 payroll (US-PAY-*, US-PORTAL-018, US-MIG-014…017) is out of scope.

## 1. Test layers and how to run them

| Layer | Where | Command | Needs | Result 29/11/2026 |
|---|---|---|---|---|
| L1 Unit / pure logic (formatting, MyKad, leave engine rounding, claims engine, CSV, reports, notifications, theme contrast) | `tests/unit/*.test.mjs` | `npm test` | nothing | **150 pass, 0 fail, 3 todo** (153 total; 138 pre-existing + 15 new) |
| L2 Static source checks (new) — every Server Action and page calls a role guard, no service-role in client code, formatting rules | `tests/unit/w3-001-static-access.test.mjs`, `w3-001-static-format.test.mjs` | `npm test` | nothing | 12 pass, 3 todo (known defects) |
| L3 SQL role-matrix suites (RLS, guards, engines; run as the `authenticated` role with JWT claims, never service-role) | `supabase/tests/*.sql` (7 existing) | `DATABASE_CA_CERT_FILE=private/supabase-ca.crt node --env-file=.env.local supabase/tests/run.cjs supabase/tests/<file>.sql` | pret-dev, rolled back | 658 pass, 1 fail (see QA-T-01) |
| L4 SQL catalog checks (new, schema-wide, no data) | `supabase/tests/w3_001_catalog_checks.sql` | same runner | pret-dev | 21 pass, 1 fail (QA-D-01) |
| L5 Live anon-key probe (new) | `tests/live/w3-001-anon-api.mjs` | `node --env-file=.env.local tests/live/w3-001-anon-api.mjs` | network | 19 pass, 0 fail |
| L6 Type check / build | — | `npx tsc --noEmit`, `npx next build` | — | tsc clean; build **passes** (first run died with a transient `ETIMEDOUT` in "Collecting page data" while the DB was busy with the suites; the re-run succeeded) |
| L7 Browser click-through, per role, 1280 px and 360 px | `docs/qa/click-through-checklist.md` | by Delivery Lead with SMP-04 / SMP-03 / SMP-01; SA steps by Albert | browser | **PENDING** |

Suite results in detail: foundation 85/86 · W2-002 91/91 · W2-003 90/90 · W2-004 130/130 · W2-005 116/116 · W2-006 73/73 · W2-007 73/73 · W3-001 catalog 21/22.

Test data policy: synthetic only; every SQL suite builds its own fixtures with `example.invalid` addresses inside one transaction and rolls back; the only data read from pret-dev outside fixtures were counts (users, MyKad-shaped values in `socso_no`).

## 2. Traceability — story acceptance criteria to tests

Status key: **A** automated and passing · **A+C** automated for the server rule, UI part pending click-through (checklist step in brackets) · **C** click-through only · **G** gap (not built or not testable here). Suite names: FND = foundation_role_matrix, 002…007 = w2_00x_role_matrix, CAT = w3_001_catalog_checks, ST = tests/unit/w3-001-static-*.

### M1 Employee master records
| Story | Criteria summary | Tests | Status |
|---|---|---|---|
| EMP-001 create record | stepper, required fields, duplicates, employee no. | 003 (create + duplicate guards), `w2-003-*.test.mjs`; UI [3.9] | A+C |
| EMP-002 MyKad validation, DOB/gender | check rules, derive DOB/gender | `w2-003-mykad.test.mjs`, 003 | A+C [3.9, 3.10] |
| EMP-003 list, filter, export | columns, 25/page, CSV with no NRIC/bank/family; MGR/EMP denied | 003 (role matrix), ST; UI [3.3, 3.4, 1.54, 2.9] | A+C |
| EMP-004 profile by role | EMP own tabs; MGR limited; non-reportee denied | 003 (EMP/MGR/ADM profile reads, manager column limits) ; UI [1.10, 2.4, 2.8] | A+C |
| EMP-005 personal/identity maintenance | edit + audit | 003, 002 (audit trigger) ; UI [3.5] | A+C |
| EMP-006 self-update contact/emergency | self fields only | 003 ; UI [1.50] | A+C |
| EMP-007 spouse/children | CRUD, MGR cannot read | 003 (T3 policies) ; UI [3.5] | A+C |
| EMP-008 employment + reporting-line checks | loop/own-manager refusals | 003, 002 ; UI [3.11] | A+C |
| EMP-009 effective-dated job changes | impact panel, data correction | 003 ; UI [3.5] | A+C |
| EMP-010 probation / confirm | confirm, extend | 003 ; UI | A+C |
| EMP-011/012 separation, withdraw | LWD, leaver leave position | 003, 004 J7 ; UI | A+C |
| EMP-013/014 statutory profile, PCB inputs | HR only | 003, CAT S19b (plaintext MyKad finding) ; UI | A+C, **defect QA-D-01** |
| EMP-015 bank details + fraud alerts | encrypted, name-match, not own | 003, 005 H6b/H6c ; UI [3.7, 3.8] | A+C |
| EMP-016 documents | private storage, restricted | 003, CAT S15–S18 ; UI [1.12] | A+C |
| EMP-017 change requests | EMP raises, ADM approves, not own | 003 ; UI [1.51, 3.12, 3.13] | A+C |
| EMP-018 mask / reveal | masked everywhere, reason, logged | 003, `format-mask-crypto.test.mjs` ; UI [3.6, 4.2] | A+C |
| EMP-019 change history, activity log | field history, access log | 002, 003 ; UI [4.2] | A+C |
| EMP-020 directory | no PII beyond directory fields | 003 ; UI [0.13] | A+C |
| EMP-021 completeness | percent/missing | 003, 007 (report) ; UI | A+C |
| EMP-022 bulk update CSV | preview, row errors, commit | `w2-003-bulk-csv.test.mjs`, 003 ; UI [3.14] | A+C |
| EMP-023 HR notes | ADM/SA only, private | 003 ; UI | A+C |
| EMP-024 prior employment | CRUD | 003 | A |
| EMP-025 org chart | render | UI [0.14] | C |
| EMP-026 rehire | new record link | 003 ; UI | A+C |
| EMP-027 admin cannot edit own sensitive | self-edit refused | 003, 004 H2 ; UI [3.8] | A+C |

### M2 Leave management
| Story | Criteria summary | Tests | Status |
|---|---|---|---|
| LEAVE-001/002 types; below-minimum warning | statutory floor, SA override with reason | 004 I1–I5, L8 ; UI [3.22, 4.10] | A+C |
| LEAVE-003 service bands | start at 0, no gaps, ≥ statutory | 004 I5–I6, B8 (SL ≥ 5y = 22) ; UI [3.23] | A+C |
| LEAVE-004 policy | LP flags | 004 (LP10 emergency), `w2-004-leave-engine.test.mjs` | A |
| LEAVE-005 accrual | 12×183/365 = 6.5 | 004 B3 | A |
| LEAVE-006 pro-ration + rounding | joiner 10/03 → 9.76 → 10.0; rounding modes | 004 B1, B2, B4, B7, B9 | A |
| LEAVE-007 mid-year band change | 12×181/365 + 16×184/365 → 14.5 | 004 B5 | A |
| LEAVE-008 apply, half days | full/half, AM/PM, reason | 004 B13, C1, C6, C7, C10, C13 ; UI [1.20–1.28] | A+C |
| LEAVE-009 working days by pattern/state holidays | Thu–Mon = 3; Selangor vs WP KL | 004 B10–B14 ; UI [1.21, 1.23] | A+C |
| LEAVE-010 balance preview | server preview | 004 (preview path), engine tests ; UI [1.20] | A+C |
| LEAVE-011 overlap, eligibility, balance | blocks | 004 C5, C7, C8, C9, C11, C12, C16, C17 ; UI [1.24–1.27] | A+C |
| LEAVE-012 split across year | 31/12 split -1/-2 | 004 C19 | A |
| LEAVE-013 withdraw | restores, task closed | 004 D17, D18 ; UI [1.30] | A+C |
| LEAVE-014 approve MGR → Admin | L1 manager, L2 Any Admin, first decision wins | 004 C3, D3–D8, E1–E4 ; UI [2.13] | A+C |
| LEAVE-015 bulk approve/decline | per-item result | 004 D5–D8 (single), UI [2.15, 3.15] | A+C (bulk loop is UI) |
| LEAVE-016 cancel approved | future self-cancel; started needs request; balance restored | 004 D15, D16, G9–G12 | A |
| LEAVE-017 on behalf | reason ≥ 10, notification | 004 C20, C21, G1–G4, G7 ; UI [3.16, 3.17] | A+C |
| LEAVE-018 sick + hospitalisation pool 60 | pool, used up | 004 H7–H9 | A |
| LEAVE-019 MC and back-dating | MC required, 3-day window | 004 C16, C17, G5–G8 | A |
| LEAVE-020/021 maternity, paternity | 98 days, eligibility | 004 C11, C18, L8 | A |
| LEAVE-022/023 replacement credits, FIFO expiry | one per date, +90 days, earliest first | 004 H11–H15 ; UI [1.31] | A+C |
| LEAVE-024 emergency flag | ≤ 3 days ahead | 004 C14, C15 | A |
| LEAVE-025 manual adjustment | reason ≥ 10, ½-day steps, not own, append-only | 004 H1–H6 ; UI [3.19, 3.20] | A+C |
| LEAVE-026/027 year-end roll-over, CF expiry | cap, forfeit, idempotent, window | 004 J1–J6, H10 ; UI [3.24] | A+C |
| LEAVE-028 balances and ledger | own ledger only | 004 D9, D13, D14 ; UI [1.3, 1.4] | A+C |
| LEAVE-029 manage all applications | list, filters | 004, FND ; UI [3.15] | A+C |
| LEAVE-030 team calendar | peers without type | 004 H17, 006 ; UI [1.8] | A+C |
| LEAVE-031/032 delegation, re-route | delegate sees, decides as Delegate, away re-route, reassign | 004 F1–F7 ; UI [2.18, 3.25] | A+C |
| LEAVE-033 remind/escalate | daily job | 004 J5 (job runs), 007 (digest) | A (escalation timing not asserted) |
| LEAVE-034 verify MC | valid/invalid + notification | 004 G8 | A |
| LEAVE-035 leaver final position | LWD pro-ration | 004 B6, J7 | A |
| LEAVE-036 entitlement override | below minimum blocked, not own | 004 I7–I9 | A |
| LEAVE-037 custom workflows | L2 Any Admin etc. | 004 (workflow seeds, L8), UI [3.25] | A+C (editor UI pending) |
| LEAVE-038 next-year balance | — | no test | **G** (unverified; Could) |
| LEAVE-039 apply form message | — | UI | C |
| LEAVE-040 opening balances | once only | 004 I10, I11 | A |
| LEAVE-041 recount on holiday change | day restored, N-06 | 004 H16 ; UI [3.37] | A+C |
| LEAVE-042 team absence warning | — | UI | C (Could) |
| LEAVE-043 seed statutory entitlements | SL 14/18/22 etc. | 004 L8 | A |

### M3 Claims
| Story | Criteria summary | Tests | Status |
|---|---|---|---|
| CLAIM-001/002 categories, 20 seeds | mileage needs rate | 005 I9, L9 ; UI [3.34] | A+C |
| CLAIM-003 limits with overrides | precedence, overlap, per month ≥ per txn | 005 B5–B9, I1, I4–I8 | A |
| CLAIM-004 settings | deadline, batch approval | 005 H23–H26, B1–B4 ; UI [3.35] | A+C |
| CLAIM-005 multi-line claim New | totals, SST, idempotent | 005 C1–C3, C5–C7, C13–C14, C17 ; UI [1.45] | A+C |
| CLAIM-006 mileage | round(km × rate, 2) | 005 B11, C1, C13 ; UI [1.42] | A+C |
| CLAIM-007 receipts from camera | upload + compress | UI [1.44]; receipt mandatory: 005 C4 | A+C |
| CLAIM-008 submit with limit and deadline validation | block/warn, 60-day rule | 005 C4, C8–C12, D1–D3 ; UI [1.40–1.43] | A+C |
| CLAIM-009 MyInvois UUID | reuse blocked | 005 D3, D6 | A |
| CLAIM-010 duplicate receipt warn | acknowledge | 005 D4, D5 | A |
| CLAIM-011 withdraw | task closed | 005 C15, C16 ; UI [1.47] | A+C |
| CLAIM-012 approve/reject single level | any ADM, first wins, reason ≥ 5 | 005 E1–E13, E17 ; UI [2.14] | A+C |
| CLAIM-015 bulk approve | — | UI [2.15] | C |
| CLAIM-016 my claims + utilisation | own only | 005 C3, I1–I3, I8 ; UI [1.9] | A+C |
| CLAIM-017 manage all + KPI | list, KPI | 005 (reads), 007 dashboard ; UI [3.26] | A+C |
| CLAIM-018 attachment bundle | zip | `w2-005-claims-outputs.test.mjs` ; UI | A+C |
| CLAIM-019 batch | create, idempotent, totals to the sen | 005 H2–H6, H21 ; UI [3.30] | A+C |
| CLAIM-020 HLB payment list | totals check, masked/unmasked | 005 H6–H8, H10–H13, `w2-005-claims-outputs.test.mjs` ; UI [3.31, 3.32] | A+C |
| CLAIM-021/022 disburse, undo | immutable totals, undo → Approved | 005 H14–H22 | A |
| CLAIM-024 AutoCount export | .xlsx | `w2-005-claims-outputs.test.mjs` ; UI [3.32] | A+C |
| CLAIM-025 on behalf | on_behalf_by, preparer cannot decide | 005 E14–E16 ; UI [3.28] | A+C |
| CLAIM-026 late override | reason ≥ 10, not own | 005 C11, D7–D10 ; UI [3.29] | A+C |
| CLAIM-027 bulk entry | grid | UI | C (Could) |
| CLAIM-028 no self-approval | claimant never, any role | 005 E5, E11–E13, D8 ; UI [2.17, 3.27] | A+C |
| CLAIM-029 copy rejected | attachments kept | 005 E18, E19 | A |
| CLAIM-030 cancel approved | claimant/peer cannot; reason ≥ 5 | 005 G1–G5 | A |

### M4 Portal
| Story | Tests | Status |
|---|---|---|
| PORTAL-001 sign in | `w2-006` / FND (lockout, idle, disabled users), 006; UI [0.1, 0.2] | A+C |
| PORTAL-002 password reset | UI [0.9] ; email not configured (D36) so link delivery cannot be tested | C, **G for email** |
| PORTAL-004 home | 006 reads; UI [1.2, 2.2] | A+C |
| PORTAL-005/006 apply leave / submit claim on a phone | server rules 004/005; UI at 360 px [1.20–1.28, 1.40–1.47] | A+C |
| PORTAL-007 my leave applications | UI [1.5] | C |
| PORTAL-008 profile | 006, 003 ; UI [1.10, 1.50] | A+C |
| PORTAL-009 documents | UI [1.12] | C |
| PORTAL-010 holiday calendar | 006 ; UI [1.7] | A+C |
| PORTAL-011 approve from phone | UI [2.21] | C |
| PORTAL-012 my team | 004 D1, D11, D12 ; UI [2.3] | A+C |
| PORTAL-013 notification centre | FND B7, B8, B13, 006 ; UI [0.6, 0.7] | A+C |
| PORTAL-014 account, delegation | 004 F ; UI [0.8, 2.18] | A+C |
| PORTAL-015 navigate by role | `src/components/shell/nav.ts` review; UI [1.1, 2.1, 3.1, 4.1]; **hidden nav is not access control: ST and the URL steps [1.53–1.59, 2.8, 2.9, 2.22, 3.43, 3.46] test the real controls** | A+C |
| PORTAL-016 download my data | 006 ; `w2-006-portal.test.mjs` ; UI [1.13] | A+C |
| PORTAL-017 install PWA | manifest static ; UI [0.15] | C |

### M5 Organisation
| Story | Tests | Status |
|---|---|---|
| ORG-001 company profile | FND E10, E11 (SA-only legal name) ; UI [3.36, 4.13] | A+C |
| ORG-002/003/004 departments, positions, grades, locations, patterns | 002 (role matrix, guards) ; UI | A+C |
| ORG-005/006/007/008 holidays (publish, replacement, special, copy) | 002, 004 H16 ; UI [3.37] | A+C |
| ORG-009 reassign reporting lines | 002, 003, 004 F7 ; UI [3.38] | A+C |
| ORG-010 system settings | 002, FND E5 (ADM cannot change control settings) ; UI [3.51, 3.52, 4.12] | A+C |
| ORG-011 cost centres, groups | 002 ; UI | A+C |

### M6 Users, access, audit
| Story | Tests | Status |
|---|---|---|
| ADMIN-001 list users | FND E2, E3 (E2 data-brittle, QA-T-01) ; UI [3.41, 4.5] | A+C |
| ADMIN-002 invite employee user | FND E13, E14 ; UI [3.42] | A+C |
| ADMIN-003 external administrator | FND G1–G5, H5 ; UI [4.9] | A+C |
| ADMIN-004 assign roles | FND H3, H4, H6, H7, E12 ; UI [4.7, 4.8] | A+C |
| ADMIN-005 disable/enable/unlock/reset | FND E8, F1, G4, G5, H8 ; UI [4.6] | A+C |
| ADMIN-006 disable leavers automatically | 003 (separation), 004 J5 | A |
| ADMIN-007 MFA for privileged roles | FND D1–D4, E1 (aal1 is not admin); 004 D7 ; **D32: MFA is off on pret-dev** ; UI [4.16] | A+C, **G on dev** |
| ADMIN-008 role reference | UI [3.45] | C |
| ADMIN-009 data-change audit | 002, 003 (audit triggers), CAT S11 | A |
| ADMIN-010 sensitive access log | 003, 005 H6b, 007 ; UI [4.2] | A+C |
| ADMIN-011 search audit | FND B6, E9, H1 ; UI [4.2] | A+C |
| ADMIN-012 access review | UI [4.4] | C |
| ADMIN-013 lockout, login history | FND B5, H2 (query allowed); lockout logic: `src/server/auth/policy.ts` ; UI [0.2] | A+C (lockout threshold not unit-tested: **G**) |
| ADMIN-014 idle timeout | policy code ; UI | C (time-based; dev idle values differ) |
| ADMIN-015 privacy notice | UI [3.49, 0.10] | C |
| ADMIN-016 anonymise past retention | **no page or job found** (nav points to `/privacy/retention`) | **G — not built** |
| ADMIN-017 breach readiness | **no page** (`/privacy/incidents`) | **G — not built** |
| ADMIN-018 data-subject requests | **no page** (`/privacy/dsr`) | **G — not built** |
| ADMIN-020 employees never see others' data | FND B1–B13, 002/003/004/005/006 EMP-vs-peer assertions (004 D2, 005 E2, C3, I2), CAT S1–S18, L5 ; UI [1.32, 1.49, 1.53–1.58] | A+C |
| ADMIN-021 managers see only reportees | FND C1–C4, 004 D1, D3, D11, D12, 005 E1, E3, H1 ; UI [2.3–2.9] | A+C |
| ADMIN-022 no self-approval | 004 E1–E10, 005 E5, E11–E13, 004 H2, 003 ; UI [2.16, 2.17, 3.13, 3.20, 3.27] | A+C |
| ADMIN-023 dates, money, time | `format-date`, `format-money` tests, ST (no locale-default; KL time zone), 005 B10 ; **defects QA-D-04, QA-D-05** ; UI [5.1–5.3, 3.55] | A+C |
| ADMIN-024 standard list controls | UI [1.5, 3.3, 3.54]; code review of `ListPage` | C |

### Reports and notifications
| Story | Tests | Status |
|---|---|---|
| REPORT-001 HR dashboard, REPORT-022 manager dashboard | 007 (dashboard functions, scope) ; UI [3.2, 2.2] | A+C |
| REPORT-002…021, 025 | 007 (role matrix, scope, sensitive flag, xlsx), `w2-007-reports.test.mjs` ; UI [3.39, 3.40] | A+C |
| REPORT-024 export to Excel | `w2-007-reports.test.mjs` ; UI [3.55] | A+C |
| NOTIF-001/002/003 triggers N-01…N-28 | 004 C4, D10, F2, G2, G8, H1, H16, J4 ; 005 C9, E8, E17, H15, H20, H24, H26 ; 007 | A |
| NOTIF-004 in-app centre | FND B7, B8 ; UI [0.6, 0.7] | A+C |
| NOTIF-005/006 digest, scheduled alerts | 007, 004 J5 | A |
| NOTIF-007 PDPA-safe email content | `w2-007-notifications.test.mjs`; template review ; UI [4.14] | A+C |
| NOTIF-008 log | 007 L1–L13 ; UI [3.50] | A+C |
| NOTIF-009 opt-out, NOTIF-010 edit templates | UI [0.8, 4.14] | C (Could) |
| Real email delivery | not configured (D36) | **G — cannot be tested** |

### M7 Migration (W2-008 — not built)
US-MIG-001…013: **G, not built** (out of scope of this review per the brief; the nav shows "Imports" and the links are dead — QA-D-02). Must-have for go-live; see sign-off conditions.

## 3. Gap register — built screens vs the GATE-2 screen inventory

Method: `docs/design/ux/screen-inventory.md` rows (R1.0) compared with `src/app/**/page.tsx` routes and `src/components/shell/nav.ts`. Field-level fidelity per screen is tested by the click-through checklist, which is pending, so "Built" below means the route exists, not that every wireframe field was verified.

| Area | In inventory (R1.0) | Route built | Missing / notes |
|---|---|---|---|
| GL global (S-GL-01…13) | 13 | 13 | MFA page exists; session-expired dialog not confirmed (click-through) |
| PT portal (S-PT-01…20) | 20 | 20 | S-PT-07 reached via `/reports`; S-PT-21…25 are R1.1 |
| AP approvals (S-AP-01…08) | 8 | 8 | probation recommendation dialog (S-AP-08) not confirmed |
| EM employees (S-EM-01…17) | 17 | 17 | built as routes plus tabs/dialogs; per-field check pending |
| LV leave admin (S-LV-01…14) | 14 | 14 | |
| CL claims admin (S-CL-01…16) | 16 | 16 | |
| OR organisation (S-OR-01…11) | 11 | 11 | company GL import (O1 CO15) and holiday IMPORT deliberately disabled/linked to unbuilt imports |
| RP reports (S-RP-01…24) | 24 | 24 | via `/reports/[report]` plus `/reports/payroll-input` |
| **IM imports (S-IM-01…04)** | 4 | **0** | **Not built (W2-008). Nav item "Imports" is live and dead-ends** |
| AC access/audit (S-AC-01…13) | 13 | 10 | **Missing: S-AC-09 data-subject requests (`/privacy/dsr`), S-AC-10 breach and incident register (`/privacy/incidents`), S-AC-11 retention and anonymisation (`/privacy/retention`)** — nav links exist for all three |
| PY payroll | R1.1 | n/a | nav hidden by `RELEASE_R11 = false` (correct) |

Dead navigation links found in `nav.ts` (QA-D-02): `/admin/imports`, `/admin/imports/reconciliation` (ADM, SA), `/privacy/dsr` (ADM, SA), `/privacy/incidents`, `/privacy/retention` (SA). A user who clicks lands on the not-found page.

## 4. Coverage gaps and what would close them

1. Browser behaviour (layout at 360 px, forms, keyboard, file chooser/camera) — nothing automated; closed only by the checklist.
2. Server Actions are not exercised end-to-end over HTTP with a session (no test sessions until today). The SQL suites call the same database functions the actions call, as `authenticated` with JWT claims, and ST proves each action calls a role guard, but zod validation and action wiring are not run. Recommendation: add a signed-in action test using the three test logins once approved for automation.
3. MFA is switched off on pret-dev (D32); the suites pin the security settings inside their transaction and so prove the rules, but the deployed MFA flow is unverified in a browser. Must be re-tested before production.
4. Lockout threshold and idle-timeout behaviour are time-based; not exercised.
5. Email delivery is untested by design (D36).
6. Load, concurrency beyond the first-decision-wins and idempotency tests (005 E9, 004 D6, C2): not tested.
7. Rate limits, backups and restore: not in scope of the test layers (security/ops).
8. Parallel-run accuracy against Kakitangan (R1.1) is out of scope.

## 5. Defects (summary; detail in `gate-3-qa-signoff.md`)

QA-D-01 plaintext MyKad in `socso_no` · QA-D-02 dead navigation links / missing S-AC-09/10/11 and imports · QA-D-03 no security headers (known) · QA-D-04 date-time shown in browser time zone · QA-D-05 report export summary money not grouped · QA-T-01 foundation test E2 hard-codes a user count.
