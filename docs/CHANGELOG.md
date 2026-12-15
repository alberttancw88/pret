# Changelog

All notable changes to PRET (Interact's internal HR & Payroll system) are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/); versioning follows
[Semantic Versioning](https://semver.org/). **Every commit is tagged with a version.**

Convention: `PATCH` bumps per commit · `MINOR` bump at each wave/gate milestone ·
`MAJOR` stays `0` until Phase-1 production launch (`1.0.0`).

## [Unreleased]

## [0.3.0] — 2026-12-15 — GATE 3 approved for Release 1.0; CT-D-21
### Changed
- Milestone: Albert approved GATE 3 for Release 1.0 (MINOR bump). 3.49 (publish the privacy notice) skipped;
  3.37 (holiday recount check) deferred until the calendar is published.
### Fixed
- Claims (CT-D-21): when the claim approver also prepared the on-behalf claim, the trail no longer names them as
  the approver — it reads "Any Admin other than {name} (who prepared it), or a Super Admin".

## [0.2.20] — 2026-12-15 — W3-006 Release 1.0 simplification (D40) and CT-D-19
### Changed
- **Release 1.0 simplification (D40, W3-006):** 17 non-core screens are hidden — gone from the menu and quick
  links, their addresses answer "Not found", their actions refuse. Nothing is deleted; `R10_SIMPLIFIED` in
  `src/lib/r10-scope.ts` brings them back. Hidden: replacement credits, delegations, entitlement overrides,
  approval-workflow setup, claims bulk entry, late-overrides list, employee bulk update, grades, work locations,
  cost centres, employee groups, org chart, notification template editing, access review, replacement-leave report.
- The late-submission override is applied from the claim itself ("Apply late override" opens the dialog there).
- Super Admin approval of disbursement batches stays off; its switch is hidden.
- Click-through checklist trimmed to match. Super Admin steps 4.6, 4.7 and 4.9 run with Albert 15/12: all pass.
### Fixed
- Audit log: MyKad and other employee-record reveals now show and search by the employee no. (CT-D-19).
### Added
- `tests/unit/w3-006-r10-simplification.test.mjs` (8 checks).

## [0.2.19] — 2026-12-14 — W3-005 remaining click-through steps and fixes
### Fixed
- Claims (CT-D-15): a line dated past the 60-day deadline now saves with a warning instead of being blocked,
  so an Admin can apply the late-submission override; submit stays blocked until the override is applied
  (BR-CLM-10 is a submit-time rule). Future dates and dates after the last working day still block the save.
- On-behalf claim form shows the employee status label ("On Probation"), not the raw code (CT-D-16).
- On-behalf submit dialog says the claim goes to the employee's manager or another Admin (CT-D-17).
- Leave balances: the As-at date box shows the default date; CSV name no longer repeats the date (CT-D-18).
### Changed
- QA docs: remaining EMP / ADM / cross-role click-through steps recorded (14 pass, 1 partial, 1 left for
  Albert); checklist 3.14 corrected to all-or-none bulk update (US-EMP-022).
### Added
- `tests/unit/w3-005-click-through-rest.test.mjs` (5 regression checks).

## [0.2.18] — 2026-12-14 — Click-through retest recorded
### Changed
- QA docs: employee and manager retests of the fixed steps (0.7, 1.7, 2.6, 2.14) pass on v0.2.17.

## [0.2.17] — 2026-12-14 — W3-004 click-through fix round
### Fixed
- `/my/holidays` and `/notifications` no longer crash (CT-D-01/02): list filter defaults moved to a plain module.
- Apply leave: entering the reason after the dates no longer leaves Submit disabled; the reason / document
  prompts appear only after Submit is pressed (CT-D-05/07). The balance panel now reconciles to the
  "Not enough balance" check (CT-D-04).
- Leave balances agree on every screen (CT-D-10): My Team and the employee profile use the same balance
  function as the balance screens; Team balances show "Entitled to date" so Entitled − Taken − Pending =
  Available. Sick and Hospitalisation leave are always the full yearly entitlement, never accrued monthly
  (migration `w3_004_statutory_medical_no_accrual`).
- "−0.0" shown as "0.0" (CT-D-03); "Waiting for Waiting for" (CT-D-06); password lockout text uses the real
  settings (CT-D-08); change requests show bank names and labels and hide unchanged fields, pickers show
  status labels (CT-D-09); claim KPI money totals exclude withdrawn and rejected claims (CT-D-13);
  notification templates are Super Admin only, with a Template column to tell N-06 / N-14 rows apart
  (CT-D-12); `/leave/ledger` without an employee opens Balances with a hint (CT-D-14).
- Wording: "1 selected claim"; a not-yet-started delegation offers "Cancel"; the Employment-Act floor is
  checked before the save confirmation on leave bands; tab hints no longer replace the tab's accessible name.
### Changed
- Admin Dashboard: compact KPI tiles (smaller number, two-line label, tighter grid) — all seven HR tiles fit
  one row on a 1440 px screen.
### Added
- `tests/unit/w3-004-fix-round.test.mjs` (7 regression checks, incl. "no Server Component imports a value
  from a 'use client' module"); `scripts/seed-receipt-objects.mjs` (synthetic receipt images for pret-dev
  seed claims, CT-D-11).
- Decisions D38 (Sick / Hospitalisation leave never accrue monthly) and D39 (an Admin who applies leave
  on behalf may approve it).

## [0.2.16] — 2026-12-07 — Dashboard KPI cards restyled
### Changed
- Admin Dashboard: all KPI cards (HR and Claims) use the pastel card style of the All Employees
  strip (lavender, sky, peach, mint in turn), at Albert's request.

## [0.2.15] — 2026-11-30 — W3-001 GATE 3 review + W3-002 fix round
### Added
- GATE 3 review pack (`docs/gate-3-review.md`), QA test plan, click-through checklist and sign-off
  (`docs/qa/`), security review (`docs/security/`); new static access/format tests, catalog suite
  and anon-API probe; W3-002 role-matrix suite (53).
- Restricted database logins `pret_app` (cannot bypass RLS) and `pret_jobs`; app runs on them
  (`DATABASE_URL`, `JOBS_DATABASE_URL`; admin URL only for local tests).
- Optional Cloudflare Turnstile CAPTCHA on sign-in, forgot-password and accept-invite (off until
  configured); security headers incl. per-request nonce CSP, frame-ancestors none, nosniff,
  Referrer-Policy, Permissions-Policy; `x-powered-by` removed.
- Nightly audit seal, retention clean-up and weekly audit purge; history back-sealed.
### Fixed
- QA-D-01: MyKad no longer copied into the plaintext SOCSO field (blank = same as MyKad); 1 row
  backfilled; DB check prevents recurrence; audit redacts MyKad-shaped values.
- H1: locked accounts are signed out on every request and in RLS.
- M1/D37a: an Admin cannot see or change HR notes, HR-private fields or HR documents about
  themselves; D37b: access-log rows Super Admin only.
- L1/L2: access-log writes through a checked writer; helper functions check the caller.
- QA-D-02 dead nav links hidden; QA-D-04 export date in Malaysia time; QA-D-05 report summary money
  format; QA-T-01 fixture-only count; `npm audit` 0 vulnerabilities (overrides for postcss, uuid).
- Decision D37. Tests: 734 SQL, unit 164/164.
### Known gaps
- GATE 3 still open: full browser click-through (incl. Super Admin steps) pending; one pre-fix
  audit row on pret-dev contains a plaintext MyKad (kept to preserve the seal; pret-dev never
  becomes production).

## [0.2.14] — 2026-11-26 — W2-007 Reports & notifications built
### Added
- Live admin dashboard (placeholder data removed), manager dashboard on Home, Employees-list KPI
  strip.
- Reports catalogue and one report viewer for 20 R1.0 reports and the individual leave report
  (P7): filters, totals, CSV / .xlsx / PDF exports (access-logged); managers team-only with
  medical leave grouped as "Medical".
- Monthly payroll-input pack for Kakitangan (no claims, D16) with export register and reversals.
- Email delivery via Resend from the outbox (prompt send after each action, daily retry sweep,
  backoff), 40 fixed PDPA-checked templates, restricted delivery outside production; reminders,
  daily digest and HR alerts (nightly job 00:20 MYT); notification log (A15) and SA-editable
  templates (A16).
- Database: 1 migration on `pret-dev` (notification templates, payroll-input export register,
  log/retry functions; RLS forced).
- Tests: W2-007 73/73 and all earlier suites; unit 138/138.
- D36: W2-007 defaults accepted.
### Fixed
- Dashboard claim tiles now link to the claims list on the same submitted-date basis as their
  counts; Reports nav links now open `/reports`.
### Known gaps
- No email is sent until Resend and the sending domain are configured. Signed-in report and
  export flows not yet exercised in a browser.

## [0.2.13] — 2026-11-24 — Sunrise review fixes
### Changed
- Purple toned down (Albert's review): soft lavender portal Home hero with white leave tiles
  (3 main types on desktop, "All n types"), soft-tint active nav item, softened sign-in gradient;
  contrast tests updated.
- Dashboard: one KPI tile structure (fixed 2-line label, 28 px number, details below, equal
  heights and widths), 3-column money summary, header rows aligned.
- Larger type scale app-wide: body/values 15 px weight 500 (16 px phone), labels 13 px, tables
  14.5 px, nothing below 12.5 px except avatar initials.
### Fixed
- Profile showed "Single" when no marital status is recorded; now "—" (PCB derivation unchanged).
- Tests: unit 117/117.

## [0.2.12] — 2026-11-23 — W2-009 Sunrise UI refresh
### Changed
- New visual design "Sunrise" (D34, D35 — GATE 2 approved) for admin and self-service, desktop and
  phone: violet primary, Plus Jakarta Sans, rounded cards, pill buttons and chips, labels above
  fields, sentence-case buttons, pastel nav icon tiles, violet hero on portal Home and sign-in,
  floating phone bottom bar and action bars, comfortable/compact density toggle on admin lists.
- About 180 hard-coded colours replaced by theme tokens. Visual change only: fields, flows, roles,
  validation and data unchanged.
### Added
- Design direction docs and Sunrise theme tokens (`docs/design/ui/refresh/`); 9 contrast unit tests
  (unit 116/116).
### Known gaps
- Signed-in screens not yet reviewed in a browser. `design-system.md` / `components.md` still
  carry the old values (revision pass to follow).

## [0.2.11] — 2026-11-23 — W2-006 Self-service portal completed
### Added
- P11 public holidays (`/my/holidays`, list and calendar) and P20 download my data (zip with JSON,
  PDF summary and README; own data only, access-logged, 7-day availability, 3 a day).
- G5 notification centre: bell with unread count on every page, panel, `/notifications` page with
  mark read / unread and CSV.
- G6 account settings: change password (re-authentication, 12-character rule, lockout, other
  sessions signed out), notification preferences with mandatory emails locked, my delegations,
  two-factor status.
- G7 privacy notice page for all users; G8 not found / no access everywhere, with denials written
  to the access log; G9 session expired with unsaved form input restored after sign-in.
- Installable web app (manifest and icons; no offline caching of personal data).
- Phone-layout pass over 41 employee/manager screens (sticky bars above the bottom bar, wrapping
  action rows, 44 px touch targets, list actions on phone).
- Database: 2 migrations on `pret-dev` (`app.export_jobs`, RLS forced).
- Tests: W2-006 73/73, W2-005 116/116, W2-004 130/130, W2-003 90/90, W2-002 91/91, foundation
  86/86, unit 107/107.
- Decisions D33 (W2-006 defaults; leaked-password protection off under D27) and D34 (modern UI
  direction, not tied to Interact's customer systems — W2-009).
### Known gaps
- Not yet exercised in a browser: signed-in portal screens, the data-file download, password change.

## [0.2.10] — 2026-11-22 — W2-005 Claims management built
### Added
- Claims setup (ADM/SA): categories (receipt rule, mileage rate, extra fields, eligibility, tax
  treatment, GL / AutoCount mapping, cost centre), limits per transaction / month / year with
  grade, department and employee overrides, claim policy settings; 20 categories seeded (PRD §7.5).
- Claims: multi-line claims with SST, mileage (km × rate), receipt photo or file per line, limit,
  deadline and duplicate checks, submit / withdraw, copy a rejected claim, limit utilisation.
- Single-level approval (D12) through the existing approval engine; no self-approval and no
  deciding a claim one entered on behalf; bulk decide; cancel an approved claim.
- Admin: claims list with CSV / .xlsx / AutoCount / receipt zip, submit on behalf, bulk entry,
  late-submission overrides.
- Month-end disbursement: batches, new-batch wizard with cheque/cash section (D23), HLB Connect
  First payment list (.xlsx + PDF, D6), mark disbursed, undo disbursement, AutoCount postings
  .xlsx (D10, layout pending template), attachment zip.
- Placeholders replaced: Home claims tiles, approvals inbox claims tabs, profile Claims tab, team
  claims.
- D31: mileage RM 0.50/km; mileage receipt required (Google Maps screenshot with start, end and km);
  full account numbers on the on-screen HLB payment list for ADM/SA, every view access-logged;
  placeholder GL and claims-payable accounts.
- D32: MFA for Admin / Super Admin off on pret-dev for testing only (D19 still applies before
  real data and in production).
- Database: 7 migrations on `pret-dev` (15 new tables, RLS forced on all); synthetic claims and
  bank details for sample employees only. `owner_employee.mjs` now advances the employee-number
  counter.
- Dependencies: `pdf-lib` 1.17.1, `jszip` 3.10.1 (pinned).
- Tests: W2-005 role matrix 116/116, W2-004 130/130, W2-003 90/90, W2-002 91/91, foundation 86/86,
  unit 97/97.
### Known gaps
- Not yet exercised in a browser. GL accounts, claims-payable account, HLB layout and bank codes
  are placeholders until Albert provides real values. C1 summary report → W2-007.

## [0.2.9] — 2026-11-20 — Version number on the sign-in page
### Added
- Sign-in page shows the app version below "PRET" (desktop brand panel and phone header),
  read from `package.json` on the server.

## [0.2.8] — 2026-11-20 — W2-004 Leave management built
### Added
- Leave setup (ADM/SA): leave types with Employment Act minimum warning, service-band
  entitlements, policy settings, approval workflows; statutory leave types seeded (D13).
- Leave engine (in the database, mirrored in TypeScript): working-day count by pattern and
  state holidays, half days, pro-rating, sick + hospitalisation 60-day pool, maternity 98 /
  paternity 7, overlap and back-date checks, EMERGENCY flag, ledger-only balances, carry-forward
  and credit expiry, year-end roll-over with preview, leaver final balance.
- Generic approval engine (ADR-0004) for leave now and claims next: multi-level workflows,
  delegation with re-routing, reassign, reminders and escalation, bulk decisions; no
  self-approval (incl. delegates) enforced in the database.
- Screens: admin L1–L14; employee apply / my leave / balances / ledger / replacement credits /
  calendar; approvals inbox and decision views; Home leave tiles; phone layouts.
- From W2-003: profile Leave tab, opening balances on new-employee wizard, leaver leave on
  separation, team leave columns.
- Nightly pg_cron job `pret-leave-daily` (00:10 MYT).
- Database: 8 migrations on `pret-dev` (22 new tables, RLS forced on all); synthetic leave
  seed for sample employees only.
- Tests: W2-004 role matrix 130/130, W2-003 90/90, W2-002 91/91, foundation 86/86, unit 82/82.
- Decision D30: W2-004 open questions accepted at their defaults.
### Deferred
- Claims parts of Home/inbox → W2-005; notification delivery, leave reports, XLSX export → W2-007;
  My public holidays (P11) and delegation tab (G6) → W2-006.
### Known gaps
- Not yet exercised in a browser. No published public-holiday calendar on pret-dev yet, so
  holidays are not deducted until one is published.

## [0.2.7] — 2026-11-19 — Cron key live, Super Admin employee record
### Changed
- `CRON_SECRET` set in Vercel; `/api/cron/daily` now rejects unauthenticated calls (401).
- pret-dev: Super Admin's own employee record created with the reserved id (via
  `supabase/seed/owner_employee.mjs`, MyKad encrypted, output never saved); FK
  `fk_app_users_employee` validated; grade, position and Petaling Jaya work location added.
- Backlog log updated (no personal data in the repo).

## [0.2.6] — 2026-11-19 — W2-003 Employee master records built
### Added
- Employee records (M1, ADM/SA): employee list with completeness, 6-step new-employee wizard
  (MyKad validation, DOB/gender derivation, duplicate check), 15-tab profile, job changes
  (effective-dated, future-dated applied nightly), probation, separation, withdraw resignation,
  rehire, documents (private Storage, logged downloads), bank details (D15), statutory and PCB
  relief profile, HR notes, change history and activity log, change-request queue and review,
  bulk update via CSV, bulk actions; NRIC and bank numbers encrypted with blind index (ADR-0003),
  masked, logged reveal.
- Self-service and team: My profile, request a change (all 9 categories), my change requests,
  my documents, team list and limited team-member profile with probation recommendation, staff
  directory, org chart.
- From W2-002: department head, O8 reporting lines (reassign, CSV), group members (incl. add by
  department/location), employee-user invites; F-ADM-06 leavers lose access automatically.
- Jobs: nightly pg_cron job (00:05 MYT); Vercel cron `/api/cron/daily` (00:15 MYT) sends scheduled
  invitations, protected by `CRON_SECRET`.
- Database: 7 migrations on `pret-dev` (26 new tables, RLS forced on all); synthetic seed of 8
  sample employees (generator `supabase/seed/w2_003_employees.mjs`); owner-record script
  `supabase/seed/owner_employee.mjs`.
- Tests: W2-003 role matrix 90/90, W2-002 91/91, foundation 86/86, unit 58/58.
- Decision D29: W2-003 open questions accepted at their defaults.
### Deferred
- Leave tab and leaver leave → W2-004; Claims tab → W2-005; compensation → R1.1; notification
  delivery → W2-007; privacy A12–A14 → later item.
### Known gaps
- Not yet exercised in a browser. `CRON_SECRET` not yet set in Vercel. Super Admin's own
  employee record not yet created (FK `fk_app_users_employee` still NOT VALID).

## [0.2.5] — 2026-11-19 — Token lifetime decision, personal-folder rule
### Added
- Decision D28: Supabase access-token lifetime stays at 1 hour (replaces 10 minutes in
  ADR-0014); PRET's live role checks and idle sign-out still apply.
- `CLAUDE.md` rule and `.gitignore` entry: Albert's personal folder is never read or committed.
### Changed
- Dev setup guide step 6 closed (D28); backlog log: idle sign-out confirmed on the live site.

## [0.2.4] — 2026-11-19 — PRET live on Vercel
### Added
- Decision D27: Supabase and Vercel on free tiers only, for dev and the live version
  (replaces the Pro plans in D20/D25); PRET's own backup job becomes mandatory before go-live.
### Changed
- PRET deployed to https://pret-zeta.vercel.app (Vercel Hobby, Singapore) from `main`;
  Vercel project re-linked to `alberttancw88/pret`; Supabase Auth Site URL and redirect URLs
  set for the live address. First live sign-in with MFA verified.
- Backlog log: Vercel setup, environment-variable mix-up and clean-up, MFA re-enrolment.
### Known gaps
- Security headers (CSP, X-Frame-Options, X-Content-Type-Options, Referrer-Policy) not yet
  set (for GATE 3). 600-second session expiry not yet verified.

## [0.2.3] — 2026-11-17 — MFA enrol fix, dev setup complete, Vercel ready
### Fixed
- Admin or Super Admin without an authenticator was sent to the code-entry screen instead of
  the QR enrolment screen; `/mfa` now enrols whenever no factor exists.
### Added
- Decision D26: PRET hosted on Vercel Hobby, including the live version (replaces Vercel Pro
  in D20).
- Vercel deployment prep: database CA cert can be supplied as base64 in `DATABASE_CA_CERT`.
### Changed
- Dev setup guide: CA cert, secret key, Data API off and first Super Admin marked done.
- First browser sign-in verified (Super Admin, MFA aal2).
### Known gaps
- Password-reset sign-in does not write a login-history row (for GATE 3).

## [0.2.2] — 2026-11-16 — W2-002 Organisation setup + Users & access built
### Added
- Organisation (M5, ADM/SA): company profile and statutory employer numbers, departments,
  positions, grades, work locations, working-week patterns (versioned, ≥ 1 rest day),
  public-holiday calendars (replacement holidays, company/special holidays, copy to next year,
  publish checks), cost centres, employee groups, system settings.
- Users & access (M6): user list, invite external administrator, assign/revoke Admin and
  Super Admin, access window, deactivate/reactivate/unlock, password and MFA reset, login
  history, role permission reference, audit & access log viewer (SA, masked values with
  logged reveal), monthly access review, company privacy notice.
- Shared contract `src/server/contracts/` (zod schemas, types, function register) used by
  both lanes; queries and Server Actions with role checks, audit and access logging.
- Database: 6 migrations on `pret-dev` (18 tables, RLS forced on all), guards for self-role
  changes, last Super Admin, rest days, unique codes; synthetic sample seed.
- Tests: W2-002 role matrix 91/91, foundation 86/86, unit 40/40.
- Invitation emails via Resend (`RESEND_API_KEY`, `PRET_EMAIL_FROM` in `.env.example`).
- Pret-dev setup progress: database CA cert installed, first Super Admin bootstrapped.
### Deferred
- To W2-003: department head, reporting lines, employee-user invite, auto-deactivate
  leavers, privacy A12–A14. Import of GL list and holidays with M9. All-users privacy-notice
  page (S-GL-09).
### Known gaps
- Not yet exercised in a browser (waits on the remaining pret-dev setup steps).

## [0.2.1] — 2026-11-16 — W2-001 Foundation built
### Added
- Next.js 15 + React 19 scaffold; MUI 7 theme (Inter, `#5A5FF2` primary, dd/mm/yyyy
  date pickers), Vercel region `sin1`.
- App shell: role-filtered left nav, collapsible rail, phone drawer + bottom bar, role chip,
  notifications panel, user menu, idle timeout.
- Shared components: StatusChip (15 status sets), ListPage, MoneyText (`RM 1,234.56`),
  DateText, empty/error/loading states, confirm and reason dialogs, toasts, dashboard tiles.
- Auth screens and server actions: sign-in, MFA enrol/verify (mandatory for Admin and
  Super Admin), accept invite, forgot/reset password (12-character rule), sign-out.
- Server-only data access (ADR-0002): Postgres via Supavisor with verified TLS, every query
  run as the signed-in user so RLS applies; live role lookup (ADR-0001).
- Field encryption for NRIC/bank numbers with key versions and blind index (ADR-0003);
  append-only audit and access log; private Storage helpers with signed URLs.
- Database (9 migrations on `pret-dev`): 22 core tables, RLS forced on all, 45 table + 2
  Storage policies, 7 private buckets, `private.bootstrap_super_admin`; synthetic seed and
  role-matrix test.
- Formatting library (`src/lib/format`) with unit tests; `/dev/components` gallery (dev only).
- Interact logo and "i" mark (high-resolution, transparent) from Albert.
- Dev setup guide `docs/guides/dev-setup-pret-dev.md`; `.env.example`.
### Known gaps
- Not yet exercised in a browser (waits on the remaining pret-dev setup steps).
- Idle-timeout re-sign-in does not keep unsaved form data; DataGrid not installed (plain
  table); `sharp` needed for upload image re-encoding.

## [0.2.0] — 2026-11-15 — GATE 2 (Design) approved
### Added
- Architecture: system design, data model (141 tables incl. R1.1 payroll design), RLS
  policies for every table, non-functional design, ADR-0001 to ADR-0016.
- UX: screen inventory (165 screens), information architecture per role, field-level
  wireframes by module, interaction notes.
- UI: MUI design-system tokens (AA-compliant palette), component specs, dashboard visuals.
- GATE 2 review pack (`docs/gate-2-review.md`) and decisions D18–D24.
### Changed
- System renamed **PRET** across docs; GitHub remote `alberttancw88/pret` recorded.
- UI reference updated to the four roles (D11) and claim statuses (D12).

## [0.1.0] — 2026-11-15 — GATE 1 (Scope) approved
### Added
- Project governance adopted from Direct Order: Delivery Lead instructions (`CLAUDE.md`),
  AI-team operating model, six specialist agent definitions, decisions log, delivery board,
  Interact UI reference and brand assets.
- Anonymised study of Interact's current Kakitangan.com setup (`docs/reference/`).
- Phase-1 scope artefacts approved at GATE 1: BRD, field-level PRD (function catalogue,
  modules M1–M10, access matrix, open questions with defaults) and user stories with
  Given/When/Then acceptance criteria. R1.0 = employee master, leave, claims, portal;
  R1.1 = payroll after a parallel run against Kakitangan.
- System named **PRET** (D17).
- Decisions D1–D16, including four roles (Super Admin, Manager, Employee, Admin),
  single-level claim approval with month-end disbursement, statutory leave entitlements,
  bank details maintained by Super Admin or Admin, and all payments made manually through
  Hong Leong Bank Connect First (AutoCount gets .xlsx exports only).
