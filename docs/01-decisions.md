# PRET — Decisions Log

**Status:** Wave 1 — for review · **Last updated:** 2026-11-15

Each item is marked:
- ✅ **Decided** — locked by Albert.
- 🔷 **Recommended** — proposed default; proceeds unless Albert objects.
- ❓ **Needs your input** — a business/legal answer the team can't invent.

---

## Decided by Albert (2026-11-15)

| # | Area | Decision |
|---|------|----------|
| D1 | Purpose | ✅ Internal HRMS & Payroll for Interact Technology Sdn Bhd only — single company, not multi-tenant, not a product. |
| D2 | Users | ✅ Interact's permanent employees, plus an **outsourced admin/finance/payroll administrator** (non-employee) who operates the system. |
| D3 | Jurisdiction | ✅ All employees Malaysian and Malaysia-based → **Malaysian law only** (Employment Act 1955 as amended 2022, PDPA 2010 as amended 2024, EPF Act, SOCSO Act, EIS Act, Income Tax Act/PCB, HRDF). No foreign-worker or multi-country rules. |
| D4 | Phase 1 scope | ✅ Employee master records · Leave management · Claims management · Web employee portal (submit leave and claims, view leave balances) · **Payroll** (amended 2026-11-15, see D5). |
| D5 | Payroll in Phase 1 | ✅ *(Amended 2026-11-15 — supersedes "payroll = Phase 2".)* Payroll is in Phase 1 scope and goes through Gate 1/2 with the rest, delivered as a **second release**: **R1.0** employee master, leave, claims, portal go live (Kakitangan payroll keeps running; approved claims handed over monthly). **R1.1** payroll — statutory deductions (EPF, SOCSO, EIS, PCB/MTD, Zakat, HRDF, PTPTN), payslips, EA forms, statutory submission files — parallel-run against Kakitangan for 2–3 months and cut over only when every payslip, statutory amount and payment list reconciles to the sen. YTD opening balances imported, so cut-over need not wait for January. |
| D6 | Bank | ✅ **Hong Leong Bank Connect First** (business). *(Amended 2026-11-15)* **No bank interface for now — manual method.** The system produces a payment list/report (salary and claim reimbursements) that HR/finance keys or uploads into HLB Connect First by hand. No bank file format, no API. |
| D10 | Accounting | ✅ *(2026-11-15)* Interact records finance transactions (payroll, claims, etc.) in **AutoCount Accounting (Cloud)**. **No direct integration** — the system offers **.xlsx exports** of payroll and claims postings for AutoCount. Exact column layout to be confirmed from an AutoCount import template / sample. |
| D7 | Stack | ✅ Same as Direct Order: GitHub, Supabase (Postgres + Auth + Storage + RLS), Next.js App Router + TypeScript, MUI + Emotion + Inter, Vercel. |
| D8 | Governance | ✅ Same framework as Direct Order: AI-team operating model, 3 mandatory gates, backlog board, SemVer tag + CHANGELOG per commit, no push without approval. |
| D9 | Current system | ✅ **Kakitangan.com** is the incumbent; data and configuration will be migrated from it. |

## Decided by Albert at Gate 1 review (2026-11-15)

**GATE 1 approved 2026-11-15.** All PRD §17 open questions not answered below are accepted at their proposed defaults.

| # | Area | Decision |
|---|------|----------|
| D11 | Roles (PRD Q3) | ✅ **Four roles:** **Super Admin** (everything) · **Manager** (of their employees) · **Employee** · **Admin** (one role covering finance, payroll and employee records). Replaces the PRD's separate HR Admin / Finance / Payroll Admin roles. |
| D12 | Claims flow (PRD Q4, Q20) | ✅ Employee submits → **one approval** by the employee's Manager **or** an Admin **or** a Super Admin → at **month end the Admin processes payment** to the employee. Statuses: **New, Submitted, Approved, Disbursed, Rejected, Withdrawn** (by employee), **Cancelled** (by manager). |
| D13 | Leave entitlements (PRD Q7) | ✅ Correct entitlements to the **statutory minimum** (Employment Act 1955 as amended 2022): fixes the four Kakitangan gaps (maternity 98, paternity 7, hospitalisation 60, service-banded sick and annual leave). |
| D15 | Bank details | ✅ Employee bank details can be maintained by **Super Admin or Admin** — no Super Admin confirmation step for Admin changes (changes still logged). |
| D16 | Payment route | ✅ **All payments go through Hong Leong Bank directly** (manual HLB Connect First, per D6) — claims reimbursements in R1.0 and salaries in R1.1. No Kakitangan payroll handover for claims. |
| D17 | System name | ✅ The system is called **PRET** (Interact's internal HR & Payroll system). GitHub repository: `alberttancw88/pret` (private), linked as `origin` 15/11/2026. |
| D14 | PDPA extras (PRD Q30) | ✅ **Not required** as system features: no data-processing-agreement fields or go-live block for the outsourced Admin, no DPO setup, no privacy-notice acknowledgement workflow. Hosting stays Singapore (R1). |

## Recommended (proceeds unless Albert objects)

| # | Area | Recommendation |
|---|------|----------------|
| R1 | Hosting region | 🔷 Supabase + Vercel in **Singapore** (closest region; Direct Order is moving there too). |
| R2 | Language | 🔷 English only in Phase 1. |
| R3 | Sign-in | 🔷 Supabase Auth email + password; Microsoft 365 / Google SSO as a later option. |
| R4 | Real data | 🔷 No real employee data in the repo, tests or seeds; migration from Kakitangan is a one-off scripted import run against production only. |

## Needs Albert's input

Tracked in `docs/product/PRD.md` → "Open Questions for Albert" once Gate-1 artefacts exist.

## Decided by Albert at Gate 2 review (2026-11-15)

**GATE 2 approved 2026-11-15** — architecture (`docs/architecture/`), UX (`docs/design/ux/`) and UI (`docs/design/ui/`) as summarised in `docs/gate-2-review.md`, with every open question at its proposed default (Q-ARCH-01–13, UXQ-01–14, UI-1–5).

| # | Area | Decision |
|---|------|----------|
| D18 | Data access | ✅ Server-only data access; Supabase Data API (PostgREST/GraphQL) off (ADR-0002). Departs from Direct Order's browser-to-Supabase pattern. |
| D19 | Security | ✅ MFA (authenticator app) mandatory for Admin and Super Admin, incl. the outsourced administrator; NRIC and bank numbers encrypted at the application layer with keys outside the database; Albert holds an offline key copy (ADR-0003, ADR-0014, Q-ARCH-08). |
| D20 | Backups & plans | ✅ Nightly encrypted off-site copy of Storage files (+ weekly logical DB dump) to a second location in Singapore; Supabase **Pro** and Vercel **Pro** (Q-ARCH-06, Q-ARCH-07). |
| D21 | Email & uploads | ✅ Same transactional email provider as Direct Order, no sensitive data in emails; no third-party malware scanning in R1.0 (Q-ARCH-05, Q-ARCH-09). |
| D22 | Second Super Admin | ✅ A second Super Admin to be added before R1.1; until then the Admin prepares payroll runs and Albert approves. **Holder to be named by Albert.** |
| D23 | Cheque/cash payees | ✅ Shown in a separate "Pay by cheque/cash" section of the claims batch, excluded from the HLB list (UXQ-06). |
| D24 | Visual | ✅ Buttons/active nav `#5A5FF2` (AA); brand `#666CFF` for accents; light mode only; phone bottom bar. Logo SVG + "i" mark **to be supplied by Albert**. |
| D25 | Supabase org | ✅ PRET projects live in the existing Supabase organisation ("Interact Direct Order"). Dev project `pret-dev`, Singapore, free plan. Production project (Pro, D20) created at Wave 4. |

## Decided by Albert during Wave 2 (2026-11-17)

| # | Area | Decision |
|---|------|----------|
| D26 | Hosting plan | ✅ PRET is hosted on **Vercel Hobby**, including the live (production) version, because Interact has very few employees. *Supersedes the "Vercel Pro" part of D20 (Supabase plan: see D27).* PRET runs on Vercel, not localhost. Albert accepts the trade-offs: Vercel's Hobby terms are for non-commercial use, Hobby has a single account owner (no team seats), and there is no Vercel support SLA. Revisit if Vercel objects or usage grows. |
| D27 | Free tiers only | ✅ *(2026-11-19)* **Supabase and Vercel on free tiers only — no paid plans**, for dev and for the live version. *Supersedes the Pro plans in D20 and D25.* Consequences accepted: Supabase Free has no restorable platform backups, so PRET's own nightly Storage copy + weekly DB dump (D20) becomes the only backup and must be built before go-live; a free project pauses after about a week with no activity (resume from the dashboard); leaked-password protection is unavailable; limits of 500 MB database and 1 GB file storage; the account's free-project allowance may be shared with Direct Order's projects when the production project is created (Wave 4). |
| D28 | Sign-in token lifetime | ✅ *(2026-11-19)* Supabase access-token (JWT) expiry stays at the **default 1 hour (3600 s)**, not the 10 minutes in ADR-0014 / system-design. Accepted trade-off: a disabled user, removed role or stolen token can stay valid for up to an hour at the token level. PRET still checks status and roles live on every request (ADR-0001) and enforces its own idle sign-out (15 min Admin/Super Admin, 30 min others). Supabase's inactivity timeout is Pro-only and not used (D27). |
| D29 | W2-003 build questions | ✅ *(2026-11-19)* Albert accepted every W2-003 open question at its proposed default and both frontend deviations: religion/OKU shown only after "Show sensitive details" (logged); photo and bank details saved right after the employee is created; bank codes/BICs and LHDN branches to be verified against HLB's list before claims payment lists go live; probation recommendations not shown to the employee; work email locked after sign-up until W2-007; no self-confirm/separate/rehire even for Super Admin; a Pending Join employee may be a manager; an Admin's own record stays in the admin view with own-record locks; E1 opens on active statuses; invites sent join date − lead days (or today); under-15 blocked / under-18 warned at join; only allowed-domain work emails can be invited. Detail: `docs/build/W2-003-{backend,frontend}-report.md` §7–8. |
| D30 | W2-004 build questions | ✅ *(2026-11-20)* Albert accepted every W2-004 open question at its proposed default: nightly job computes every employee's entitlement incl. his own from his join date (Q-W4-01); public holidays deducted only once the year is published; EA floor = statutory 8/12/16 × completed months; EMERGENCY flag also on back-dated leave of any type; Marriage / Study-Exam / Emergency types stay inactive until confirmed (Q7); team-absence warning at 3 people; maternity allowance indicator as PRD §9.13; paternity may start before expected confinement; approvers without a portal account re-route to their manager, else Admin; cancellation approved at level 1 only (+ Admin); cancel-after-start reason required (≥ 10 characters); Admin override is a separate button with reason; reassign per approver from Delegations; replacement-credit detail as a page. P11 My public holidays and G6 delegation tab moved to W2-006. Detail: `docs/build/W2-004-{backend,frontend}-report.md`. |
| D31 | W2-005 build questions | ✅ *(2026-11-22)* Albert's answers: (1) AutoCount layout stays the PRD proposal until the template arrives (Q37); (2)(3) GL accounts, claims-payable account, HLB layout and bank codes use **placeholders** for now — Albert provides real values and tests once the Delivery Lead says the module is ready; (4) tax treatments as PRD default (Q24); (5) **mileage rate RM 0.50/km** (Q19; replaces RM 0.60); (6) **HLB payment list (C12) shows account numbers in full on screen** for ADM/SA, every view access-logged (replaces the masked-on-screen default); (7) N-60 late-override notification OK; (8) attachment zip cap 300 files / 9.5 MB OK; (9) **mileage claims need a receipt: a Google Maps screenshot showing a clear start point, end point and the distance in km**; (10) phone photos > 2 MB re-encoded OK; (11) C3 bulk-entry column order OK; (12) Home "Team claims submitted" opens Approvals ▸ Claims OK. Detail: `docs/build/W2-005-{backend,frontend}-report.md`. |
| D32 | MFA on the test system | ✅ *(2026-11-22)* Albert keeps **MFA for Admin / Super Admin switched off on `pret-dev`** for testing (he changed it in Settings on 20/11, together with idle timeouts 120/60 min and a 10-minute lockout). **D19 still applies:** MFA must be switched back on before any real employee data is entered and in production. Tracked as a GATE 3 / go-live checklist item. |
| D33 | W2-006 build questions | ✅ *(2026-11-23)* Albert accepted W2-006 at its proposed defaults: data file available 7 days, max 3 a day; HR notes, separation details, probation recommendations and audit trail left out of the file (data-subject request instead); action-required and security emails cannot be switched off; expired files purged in the later retention item; the listed screen-level deviations. **Leaked-password protection stays off** — it is a paid Supabase feature and D27 keeps free tiers; recorded as a known limitation. |
| D34 | Visual design direction | ✅ *(2026-11-23)* Albert wants a **more modern UI for both the admin side and the self-service portal**, and it **need not match Interact's customer-facing business systems**. Supersedes the "match Interact's UI" constraint of D7/D24 and `docs/design/reference-interact-ui.md` for look and feel; field-level content, flows, roles and the rules (dd/mm/yyyy, RM 1,234.56, every list with search/filters/pagination/CSV, AA contrast) are unchanged. New design goes through GATE 2 (Albert picks a direction) before it is built (work item W2-009). |
| D35 | GATE 2 for W2-009: Sunrise | ✅ *(2026-11-23)* **GATE 2 approved.** Albert chose **direction B · Sunrise** (`docs/design/ui/refresh/directions.md`) for **both the web portal (admin + self-service, desktop) and mobile web**: violet primary `#6D28D9`, Plus Jakarta Sans, large rounded cards (20 px), pill buttons, pastel tiles, violet hero on portal Home, floating bottom bar on phones. Albert did not answer the five smaller UI questions, so the designer's recommendations apply until he says otherwise: sentence-case buttons, labels above fields, comfortable list rows (compact optional on admin lists), no dark mode in this release, current PNG logo until a mark-only SVG is supplied. Rules unchanged (AA contrast, dd/mm/yyyy, RM 1,234.56, lists with search/filters/pagination/CSV). Replaces D24's visual tokens. |
| D36 | W2-007 build questions | ✅ *(2026-11-26)* Albert accepted W2-007 at its proposed defaults: email delivery **restricted** (allowed domain + `PRET_EMAIL_TEST_RECIPIENTS`) everywhere except production, where `PRET_EMAIL_DELIVERY=live` is set; unsent emails expire after 72 h (the 28 dev rows queued since W2-003 are suppressed); employee-master sensitive columns (MyKad, bank) show in full when ticked, access-logged, no reason prompt; N-58 holiday-calendar reminder weekly from 01/11; Resend free plan (~100/day) is enough; N-52 account-locked email not reaching the locked user is fixed in a later item; phone report action layout, EMP P7 entry via My balances, admin-managers use Admin ▸ Reports. Real email needs Albert to set up Resend (API key, verified sending domain with SPF/DKIM/DMARC) and Vercel env `RESEND_API_KEY`, `PRET_EMAIL_FROM`, `PRET_APP_URL`, `PRET_EMAIL_DELIVERY=live` (production). |
| D37 | GATE 3 fix round decisions | ✅ *(2026-11-29)* Albert approved fix round **W3-002** (`docs/gate-3-review.md` §3) and: **(a)** an Admin cannot see or edit HR notes or HR-only documents about themselves (another Admin/SA handles them); **(b)** access-log rows are **Super Admin only**, incl. on the employee activity tab (PRD §3); **(c)** privacy admin screens F-ADM-16/17/18 are built before production as **W3-003**, with a manual register until then; **(d)** after the fix round Albert updates `DATABASE_URL` in Vercel to the new restricted database login. GATE 3 itself stays open until the fix round and the browser click-through are done. |
| D38 | Sick / hospitalisation leave accrual | ✅ *(2026-12-08)* Albert confirmed: **Sick and Hospitalisation leave are the full yearly entitlement from 1 January and never build up month by month** (Employment Act s60F). Joiners and leavers are still pro-rated. The company accrual policy (monthly build-up) applies to Annual Leave and other banded types only. Enforced in `app.entitlement_method_for` (migration `w3_004_statutory_medical_no_accrual`, W3-004, CT-D-10). |
| D39 | Approving leave applied on behalf | ✅ *(2026-12-08)* Albert confirmed: an **Admin who applies leave on an employee's behalf may also approve it** ("Approve as Admin (override)" stays available to them). No maker-checker split for on-behalf leave; the application and the approval are both recorded against the Admin in the approval trail and audit log. Closes the click-through observation from step 3.x (W3-001/W3-004). |
