# Click-through results (localhost, v0.2.16, 07/12/2026) — working notes

Facts: SMP-03 reportee = SMP-05. SMP-04 manager = SMP-02 (no login). SMP-01 reportees = SMP-02, SMP-08.
Refs: SMP-03 LV-2026-00001 (approved), CL-2026-00001 (new). SMP-04 LV-2026-00003 (pending), CL-2026-00002 (submitted).
SMP-05 LV-2026-00005 pending, CL-2026-00003 submitted. SMP-01 CL-2026-00004 approved. SMP-08 CL-2026-00005 approved.
Lockout threshold 5 / 10 min.

## EMP (SMP-04)
- 0.1 P (login card, logo, version)
- 0.2 P (generic "Email or password is incorrect." x3, then correct login OK)
- 1.1 P (Home, My Leave, My Claims, My Profile, Directory only)
- 1.2 P (greeting, balances, pending items, claims summary, no Team panel). Note: "My payslips" quick action tile shown — check where it goes.
- 0.5 P (Not found or no access inside shell, Go to home; 404)
- 1.53–1.58 P (all 13 URLs 404 "Not found or no access"; raw HTML has no other-employee data). Note: tab title shows route name e.g. "Employee · PRET" on denial (cosmetic).
- 1.59 P (/reports: only "Leave report by individual")
- 1.32 P (/my/leave/LV-2026-00001 of SMP-03 → 404); 1.49 P (/my/claims/CL-2026-00001 → 404)
- 1.3 P with cosmetic: "Taken −0.0" negative zero shown on every card (CT-D-03 low)
- 1.4 P (ledger, dd/mm/yyyy, running balance)
- 1.5 P (LV-2026-00003 Pending L1, search/filters/CSV/pagination)
- 1.7 **F** — /my/holidays HTTP 500 (CT-D-01): server page imports MY_HOLIDAY_FILTERS from a 'use client' module → undefined → .split crash
- 0.7 **F** — /notifications HTTP 500 for all roles (CT-D-02), same cause (NOTIFICATION_FILTERS from NotificationsList 'use client')
- 1.8 P (colleagues shown as "On leave" only, type hidden; nobody on leave in Dec)
- 1.9 P (own claim only, limit utilisation RM 300.00, CSV/filters)
- 0.4 P (phone: bottom bar Home/Leave/Claims/Profile/More; no horizontal scroll at 375 px)
- 1.10 P (11 tabs; no HR notes/audit/employer flags)
- 1.11 P* — own MyKad shown in full (spec US line 147: own MyKad in full, no log) → checklist expectation wrong (QA test defect). Own bank masked + Show (logged note) works.
- 1.12 P (empty state "HR hasn't shared any documents")
- 1.13 P (zip generated, "keep it safe" warning, 7-day availability)
- 1.20 P (3.0 days, balance after). Phone typing via tool failed (tool limitation), done at desktop; phone layout checked.
- 1.21 P (6.0 days, Sat off / Sun rest not counted)
- 1.22 P (single day AM = 0.5)
- 1.23 N/A — no 2026 holidays in pret-dev (only 8 draft 2027); app shows warning "2026 holiday calendar not published… recounted then". 25/12/2026 counted as working day for that reason.
- 1.24 P ("You already have leave on 30/11/2026 (LV-2026-00003)")
- 1.25 P (blocked "Not enough balance") — but see CT-D-04
- 1.26 P ("Medical certificate required")
- 1.28 P (LV-2026-00007 Pending L1; re-routed to SMP-01 because SMP-02 has no login — by design, trail says "Re-routed: approver unavailable")
- 1.29 P, 1.30 P (withdrawn; CLEANUP done)
- **CT-D-04 (Medium)** AL "available" shows 3 different figures: Home 9.5 (accrual-earned − pending), Apply panel "Available now 12.0", block message "you have 10.0 days available to apply". Confusing for staff.
- **CT-D-05 (High)** Apply leave: when the type requires a reason and the user fills dates BEFORE the reason (normal top-down order), server preview returns block "Please give a reason." and is not re-run when the reason is typed → Submit stays disabled for good. Cause: ApplyLeaveForm preview effect deps exclude f.reason. Workaround: type reason first.
- **CT-D-06 (Low)** Approval trail text duplicated: "Waiting for Waiting for Sample Employee One".
- CT-D-07 (Low) Validation banner "Please give a reason." appears before the user presses Submit (from the preview block).
- 0.3 P (desktop shell: collapsible nav, bell, role chip Employee)
- 0.6 P (bell panel "You're all caught up", View all link)
- 0.8 P (EMP tabs Password, Notifications; no Delegation)
- 0.9 P (6-char refused, rule list). **CT-D-08 (Low)** text says "Five wrong current passwords lock the account for 30 minutes" but lockout_minutes = 10.
- 0.10 P ("No privacy notice has been published.")
- 0.11 P, 0.12 P (sign out; Back and pasted URL → /login)
- 0.13 P (directory: name/position/department/location/work email/phone only)
- 0.14 P (names + positions only), 0.15 P (manifest JSON, short_name PRET)
- 1.27 not run (Maternity) — low priority
- 1.31 P ("Replacement credit is only for work on a rest day, off day or public holiday")
- 1.40 P (chip "Exceeds RM 300.00 per transaction (blocked)"; submit refused server-side)
- 1.41 P ("Line 1: Attach the receipt.")
- 1.42 P (20 km × RM 0.500 = RM 10.00, read-only)
- 1.43 P ("Older than 60 days — Admin override required")
- 1.44 P (receipt upload, shows file chip; no thumbnail; >2 MB phone re-encode not testable here)
- 1.45 P (CL-2026-00007 New, editable), 1.46 P (Submitted, routed SMP-01 or any Admin), 1.47 P (Withdrawn; CLEANUP), 1.48 P (edit URL → 404)
- 1.50 P ("Saved. HR has been notified."; reverted)
- 1.51 P (CR-2026-00001 Submitted — left open for ADM step 3.12), 1.52 P (account masked; no approve control)
- **CT-D-09 (Medium)** Change-request detail shows raw values: bank as UUID, "savings", "bank_transfer", "false"; labels suffixed "(new)"; unchanged fields listed as changes.
- 1.6 CSV export not opened (download) — covered by 3.55 later.

## MGR (SMP-03)

(run 08/12/2026, prod build on localhost, pret-dev)
- EMP essentials repeated for SMP-03: home, balances, pending items render. PASS
- 2.1 PASS — nav adds Approvals (badge 2) + My Team (5 items); no admin menus
- 2.2 PASS — Manager panel: approvals waiting 2, team on leave today/this week, probation due, team claims
- 2.3 PASS — /team shows only SMP-05; search, filters, paging
- 2.4 PASS — limited profile (contact, emergency, employment); no MyKad/bank/family/statutory/salary/docs
- 2.5 PASS — /team/leave only SMP-05 (CSV not downloaded)
- 2.6 FAIL → CT-D-10 — SMP-05 SL: /team/balances Entitled 14.0 Taken 0 Pending 0 Available 13.5 (doesn't add up); /team shows AL 4.0 / SL 14.0 but /team/balances AL 3.0 / SL 13.5. Also "As at date" field shows empty dd/mm/yyyy while table says as at 08/12/2026.
- 2.7 PASS — /team/claims only reportee; RM format; "Batch and bank details are not shown"
- 2.8 PASS — /team/SMP-04 and /team/SMP-01 → "Not found or no access" (404). CHECKLIST ERROR: 2.8 uses SMP-05 as "not a reportee", but SMP-05 IS SMP-03's reportee.
- 2.9 PASS — /employees/SMP-05 404
- 2.10 PASS — tabs Leave 1, Claims 1 = badge 2; only reportee items
- 2.11 PASS — LV-2026-00005 detail: balance, overlaps, trail, Approve/Reject. (CT-D-06 "Waiting for Waiting for" seen again; trail "Re-routed: approver unavailable; Re-routed" repeats the word)
- 2.12 PASS — reject with empty comment blocked ("at least 5 characters")
- 2.13 PASS — approved; now Pending L2 (current_level 2); N-01 sent to admins. Checklist note: N-02 is final-approval only (PRD), so no employee notification at L1 is correct.
- 2.14 PARTIAL — CL-2026-00003: lines, limit table, Approve/Reject; reject with 3 chars blocked. Receipt viewer → "Not found or no access": seed receipt records have NO storage objects (0 files under claims/seed/) → test-data gap (CT-D-11), retest with a real upload.
- 2.15 PARTIAL — only 1 item left; bulk approve of CL-2026-00003 shows per-item result list "Approved: 1 of 1". 2-item bulk not run. Dialog title "Approve 1 selected claims" (plural).
- 2.16 PASS — own LV-2026-00001: "You can't decide your own leave", no controls
- 2.17 PASS — own CL-2026-00001: no approval controls
- 2.18 PASS — delegation to SMP-04 14–18/12/2026 created (Scheduled), ended (Ended); N-17 sent both times. CLEANUP done. Minor: "End now" text for a not-yet-started delegation says "stops receiving your approvals today".
- 2.19 PASS — Team reports: Probation due, Leave balances, Who's on leave, Leave by individual; "My team only"
- 2.20 PASS — /reports/employee-master 404
- 2.21 PARTIAL — phone /approvals: no horizontal scroll, bottom nav OK; queue empty so approve-from-phone not run
- 2.22 PASS — /leave/applications, /claims, /claims/batches, /dashboard, /users, /organisation, /settings all 404

Data changes in pret-dev from MGR run: LV-2026-00005 now Pending L2 (for ADM 3.x); CL-2026-00003 Approved.

## ADM (SMP-01)
- 3.1 PASS — all admin menus present; no SA-only items; no Imports, no DSR/incidents/retention (QA-D-02 known)
- 3.2 PASS w/ notes — HR + Claims panels load; RM format. CT-D-13: Claims "This month" counts all 0 but Total RM 20.00 (withdrawn CL-2026-00007 counted). "PH calendar 2027 – Not started" although 8 draft 2027 holidays exist.
- 3.3 PASS — 1–8 of 8, columns, filters (search not exercised in detail)
- 3.4 NOT RUN — CSV not downloaded/opened
- 3.5 PASS — 15 tabs; MyKad ******-**-0001; bank ••••••0003. (a11y: Compensation/Payslips tabs are named "Release 1.1" in the accessibility tree)
- 3.6 PASS — reveal needs a reason (picked from a list: Statutory submission/Payroll/Bank verification/Employee request/Other — not free text ≥5 chars as checklist says); value then shown. Log entry to verify as SA (4.x).
- 3.7 NOT RUN — bank edit with proof (left SMP-03 bank unchanged)
- 3.8 PASS — own record: banner "This is your own record… locked"; no Edit bank details
- 3.9 PARTIAL — stepper 1–6; synthetic MyKad (900101-14-••••) → DOB 01/01/1990, gender Male. Employee NOT created (avoid test residue); duplicate check not run.
- 3.10 PASS — 11 digits → "MyKad must be 12 digits."
- 3.11/3.38 PASS — Reporting lines: reassign SMP-03 under SMP-05 → "Reporting line would create a loop." (manager change is not on the Employment edit form; it's via Add job change / Reporting lines). Note: SMP-03 is offered as a new-manager option for themselves.
- 3.12 PASS — CR-2026-00001 approved & applied 08/12/2026 08:04 (SMP-04 bank now ••••0044). CT-D-09 seen again (raw codes, bank shown as UUID, "(new)" on every label).
- 3.13 NOT RUN — no own change request created
- 3.14 NOT RUN — bulk update
- 3.15 PASS — all 6 applications incl. INT-001 (not opened); bulk approve/MC filter not exercised
- 3.16 PASS — on-behalf reason "short" → "must be at least 10 characters"
- 3.17 PASS w/ note — SL on behalf for SMP-05 dated 27/11/2026 created LV-2026-00008 (flags EMERGENCY + On behalf; no explicit "back-dated" flag; form says "Beyond the 3-day back-date window — recorded as on behalf"). MC upload works. CLEANUP: withdrawn on behalf. Note: the ADM who applied on behalf is offered "Approve as Admin (override)" on the same application (maker-checker question; claims forbid this per 3.28).
- 3.18 NOT RUN separately (balances seen in 2.6)
- 3.19 PASS — +1.5 AL for SMP-05 → "now 5.5 days"; −1.5 → "now 4.0 days". (Proves true AL = 4.0; /team/balances & apply-on-behalf show 3.0 → CT-D-10.) N-10 not checkable: SMP-05 has no login.
- 3.20 PASS — own record excluded from picker ("Your own record is excluded")
- 3.21 FAIL/GAP — /leave/ledger → 404; no Ledger item in the menu
- 3.22 PASS — ML 60 → "Below Employment Act minimum… at least 98… Only a Super Admin can override"; DB unchanged (98.0)
- 3.23 PASS — SL band 0–2y = 10 → server refuses ("10.0 days is below the statutory 14.0"). UX: "Save bands?" confirm shown before refusal; DB unchanged.
- 3.24 PASS — window 01/12/2026–31/01/2027 open; blocked "Publish the 2027 holiday calendar first". Not run. (Checklist text "today is 29/11" outdated.)
- 3.25 PASS (list) — reassign not run. Stale dev text on page: "Claims arrive with W2-005."
- 3.26 PASS w/ note — KPI strip, header/line, filters, exports present. KPI Total RM 610.90 includes Withdrawn (RM 20.00) and Rejected (RM 80.00) claims → CT-D-13. Seeded approvals show empty approver name ("· 22/11/2026").
- 3.27 PASS — own CL-2026-00004: "You can't decide your own claim."; no controls
- 3.28 NOT RUN
- 3.29 NOT RUN
- 3.30 PASS — PB-2026-001 Draft; own claim CL-2026-00004 correctly excluded; RM 365.60. Review step lists SMP-05 (no bank) in both the HLB table (blank) and the cheque/cash table (display only).
- 3.31 PASS — full account no. with "Viewing is logged"; SMP-05 only under cheque/cash; total ✓ matches
- 3.32 PARTIAL — outputs v1 generated (HLB .xlsx, HLB PDF, AutoCount .xlsx); files not opened
- 3.33 PASS — payment date 15/12/2026 → "must be today or earlier". CLEANUP: batch cancelled.
- 3.34 PASS — 20 categories; EMP-TRANS & EMP-TRAVEL RM 0.500/km. GL accounts are placeholders "TBC-…" (Albert to supply before go-live).
- 3.35 PASS — "Super Admin approval of disbursement batches" read-only for ADM
- 3.36 PASS — legal name, SSM, addresses, statutory nos., bank read-only ("Only a Super Admin can change this"); phone/email/website + GL codes editable
- 3.37 NOT RUN — holiday add/remove
- 3.39 PASS (load) — all 21 report pages return 200 without error; Payroll-input pack opened (Sensitive — access is logged). XLSX/PDF exports not run.
- 3.40 PASS — Dec 2026 pack: sheets Joiners(1) Leavers(1) Job changes(1) Bank changes(1)…; "No claims sheet" note
- 3.41 PASS — only employee users + own row (no INT-001/SA)
- 3.42 NOT RUN — no invite sent (form shows no role selector)
- 3.43 PASS w/ deviation — /users/new?type=external returns the invite page (200) but "External administrator (Super Admin only)" radio is disabled and the form is the employee-user form. Checklist expected not-found.
- 3.44 PASS — "You can't change your own roles or status"; controls disabled
- 3.45 PASS — read-only role reference
- 3.46 PARTIAL → CT-D-12 — /audit, /audit/access-review → 404 ✓; /notifications/templates → 200 for ADM (code comment: "ADM / SA can list and view; only SA edits") but spec S-AC-13 / F-NTF-05 say SA only. Also N-06 and N-14 rows listed twice.
- 3.47 RECORDED — /privacy/dsr, /privacy/incidents, /privacy/retention → 404 (QA-D-02, as expected-actual)
- 3.48 RECORDED — /admin/imports 404; no Imports nav item (W2-008 not built)
- 3.49 NOT RUN — privacy notice publish (would affect all users)
- 3.50 PASS — "Email is not configured… 33 queued"; only interact.com.my/test list emailed; no email sent
- 3.51/3.52 PASS — /settings all read-only for ADM; per PRD F-ORG-12 ADM edits leave/claims/payroll operating settings, which live on Leave policy / Claims settings pages (Claims settings editable ✓)
- 3.53 PASS — 360 px: /dashboard /employees /leave/applications /claims no page-level horizontal scroll; filters behind a "Filters" button; bottom nav
- 3.54 NOT RUN
- 3.55 NOT RUN — no downloads opened

Data changes in pret-dev from ADM run: CR-2026-00001 approved (SMP-04 bank ••••0044); LV-2026-00008 created+withdrawn; AL adj +1.5/−1.5 SMP-05 (net 0); PB-2026-001 created+cancelled; MyKad reveal of SMP-03 logged. New-employee wizard not saved.

## 5. Formatting sweep
- 5.1 PASS — no ISO/US/month-name dates on 22 scanned pages; all dates seen dd/mm/yyyy, times HH:mm
- 5.2 PASS w/ note — RM n.nn everywhere, no $/MYR; "−0.0" (CT-D-03) seen again on apply-on-behalf balance
- 5.3 NOT RUN
- 5.4 PARTIAL — Enter submits login; focus ring not inspected
- 5.5 NOT RUN
- 5.6 PARTIAL — see 2.21 / 3.53
- Raw codes in pickers (on_probation, notice_period, confirmed) on apply-on-behalf / adjustment employee pickers → add to CT-D-09

## New defects (MGR/ADM)
- CT-D-10 (High) Leave balances differ between screens. SMP-05 ledger: AL 3+1 adj = 4.0, SL 14, HL 60. /team shows AL 4.0 / SL 14.0; /team/balances & apply-on-behalf show AL 3.0 (adjustment ignored), SL 13.5 / 13.0 ("earned to date" — SL accrues monthly), HL 56.5. /team/balances row "Entitled 14 · Taken 0 · Pending 0 · Available 13.5" doesn't add up. POLICY Q for Albert: should Sick/Hospitalisation accrue monthly at all?
- CT-D-11 (Low, test data) Seed claim receipts have file records but no storage objects → viewer "Not found or no access".
- CT-D-12 (Low) ADM can open /notifications/templates (spec: SA only); N-06 and N-14 listed twice.
- CT-D-13 (Medium) Claims KPI totals include Withdrawn and Rejected claims (/claims RM 610.90; dashboard "this month" RM 20.00 with all counts 0).
- CT-D-14 (Low) /leave/ledger page missing (checklist 3.21) — confirm whether a ledger screen is in scope.
- Observations (Low): stale "Claims arrive with W2-005" text; "Approve 1 selected claims"; "End now" text on a not-yet-started delegation; Save-bands confirm before statutory refusal; a11y tab names "Release 1.1"; on-behalf applicant offered "Approve as Admin (override)" (maker-checker question).

## Remaining steps run 14/12/2026 (v0.2.18 build, then rebuilt with W3-005 fixes)

EMP (SMP-04)
- 1.6 PASS — My leave CSV: only SMP-04's 2 rows (LV-2026-00007, LV-2026-00003), dates dd/mm/yyyy
- 1.27 PASS — Maternity Leave offered (98 consecutive days); start 04/01/2027 → end 11/04/2027 auto, read-only. Not submitted.

ADM (SMP-01)
- 3.4 PASS — filtered export (q=Sample, 8 rows); 16 columns, no MyKad, bank, religion, OKU or family columns; join date dd/mm/yyyy
- 3.7 PASS — SMP-08 bank edited to synthetic ••••0088; holder-name mismatch warning, save blocked until "Continue anyway"; proof required; saved masked, history row added, notice that the employee and SA are notified
- 3.13 PASS — CR-2026-00002 (SMP-01's own legal-name request) shows "You can't decide your own request", no decide buttons. CLEANUP: CR-2026-00002 cancelled by SMP-01
- 3.14 PASS (checklist corrected) — row-level errors shown, error report CSV downloads; with any error COMMIT is disabled ("All or none are applied" — US-EMP-022 AC, WF E14). Valid-only file committed (SMP-07 position → SMPADM) and CLEANUP reverted to SMPENG (2 job-history rows on SMP-07)
- 3.18 PASS — grouped by department, Entitled − Taken − Pending = Available on every row, CSV correct. Found CT-D-18 (as-at box blank; CSV name had the date twice) — fixed
- 3.28 PASS — CL-2026-00008 for SMP-08 (RM 25.50) created and submitted on behalf; "another approver must decide", no approve button. Left Submitted for the SA run. Found CT-D-16 (raw "on_probation") and CT-D-17 ("goes to your manager") — fixed
- 3.29 FAIL → fixed → PASS — CT-D-15: the line form refused to save a line older than 60 days, so no late line could exist and the override screen was unreachable. After the fix: SMP-06 draft CL-2026-00009 saved with the warning; submit blocked "Line 1: Older than 60 days — Admin override required"; override reason < 10 chars refused; override applied, listed, line shows "Late (override)". CL-2026-00009 left as an unsubmitted draft
- 3.37 PARTIAL — company holiday 24/12/2026 added (All states required) and deleted. Recount N-06 not testable: the 2026 calendar is an empty draft (nothing published)
- 3.42 PASS — invite form: role fixed to Employee, "External administrator" disabled. Not sent (would create a login)
- 3.49 NOT RUN (Albert) — publishing cannot be undone and notifies every user; publish with the real wording
- 3.54 PASS — /employees sort by full name asc/desc correct; rows per page 10/25/50/100; CLEAR resets search, keeps sort/rows
- 3.55 PASS (content) — every CSV captured: dd/mm/yyyy, money 2 dp, no MyKad/bank in lists, correct headers; CSVs carry a UTF-8 BOM. Not opened in Excel

Cross-role
- 5.3 PASS — data-export request 14/12/2026 12:39 = Malaysia time (PC is in Asia/Kuala_Lumpur, so no difference to record)
- 5.5 PASS — Save with the network failing (fetch rejected): "Something went wrong. Your preferences were not saved.", no crash page

Data changes in pret-dev (14/12): SMP-08 bank → ••••0088 holder "SAMPLE PERSON OTHER" (synthetic); CR-2026-00002 created+cancelled; SMP-07 position changed+reverted; CL-2026-00008 submitted on behalf (pending); CL-2026-00009 New draft with a late override; holiday added+deleted; SMP-01 data-export file generated (not downloaded).

## SA steps (section 4), run with Albert 14/12/2026 — v0.2.19, localhost (pret-dev)
Albert signed in with his own SA account in the Browser pane; the Delivery Lead drove the steps.
- 4.1 PASS w/ known gap — SA nav adds Audit & access log, Access review, Privacy notice, Notification log, Notification templates, Settings; Users & access includes "Invite external administrator". DSR / Breach / Retention absent (QA-D-02, see 4.15).
- 4.2 PARTIAL → CT-D-19 — step-3.6 reveal found (filter Action = Reveal): 08/12/2026 08:02:54 (stored 00:02:54 UTC, so Malaysia time ✓), actor SMP-01 (ADM, MGR, EMP), reason Payroll, category Identity, field nric; detail dialog states log is append-only. **But** the entry shows only "employee / 1 employee(s)" — it does not name SMP-03, and searching entity reference "SMP-03" finds nothing (entity_ref not recorded on reveal entries).
- 4.3 PASS — row menu offers only "View entry"; DB triggers block UPDATE / DELETE / TRUNCATE on audit.audit_log, audit.access_log and audit.daily_seals.
- 4.4 PASS — monthly review (Nov 2026): 2 privileged-role-change flags, 4 users with roles / last login / days since login, external users section (none), Mark reviewed + CSV.
- 4.5 PASS — all 4 users with type, linked employee, roles, status, last login, MFA; no external admins exist yet.
- 4.12 RECORDED — MFA required for privileged roles = **OFF** (D32: must be ON for production); idle time-out 120 min (employees) / 60 min (Admin, SA); lockout 5 attempts / 10 min; invite link 72 h; allowed login domain interact.com.my.
- 4.14 PASS — 40 templates incl. Template column (CT-D-12 fix); none contains NRIC / MyKad / account number / salary / diagnosis text; editor states those placeholders are not available. Low: N-41 preview subject uses the generic sample "Leave to approve…" (sample {title} is not event-specific) — CT-D-20.
- 4.15 KNOWN GAP (QA-D-02) — /privacy/dsr, /privacy/incidents, /privacy/retention → 404; /privacy/notice → 200.
- 4.16 N/A — MFA off on pret-dev (D32).
- Note: one /audit request returned 500 from a transient DNS failure on the test Mac (ENOTFOUND for the Supabase pooler); retried fine — not an app defect.
- 4.6 PASS (15/12/2026): SMP-04 disabled with a reason → status Disabled, auth ban set (sign-in refused; checked in the database rather than by signing in as SMP-04, so Albert's session was kept); re-enabled → Active, ban cleared. **Cleanup done.**
- 4.7 PASS (15/12/2026): own account page shows "You can't change your own roles or status"; no Save roles button; `setUserRoles` refuses self-change on the server.
- 4.9 PASS (15/12/2026): external admin `qa-external-4-9@example.invalid` (QA Dummy External Admin, provider QA Test Provider, access 15/12/2026–31/01/2027) created as Invited, role Admin · External only (no EMP/MGR offered); invitation `sent_at` empty, nothing in the email outbox (delivery restricted, D36). The record stays (expires 31/01/2027); remove before go-live with the other QA logins.
- Note: the date field takes typed digits only key-by-key in the browser tool — tool quirk, not an app bug. 4.4, 4.11, 4.14 removed and 4.8, 4.10, 4.13 dropped by D40 (see checklist).

### W3-006 — R1.0 simplification (D40) and CT-D-19, retested on localhost 14/12/2026 (SA session)
- Nav: 50 links; none of the 17 hidden routes appear. Hidden routes (incl. sub-routes such as `/approvals/credits/{no}`, `/notifications/templates/{code}`) → 404 "Not found or no access"; 15 core routes → 200.
- Home has no "Request replacement credit" tile; My Leave has no Credits tab; Approvals has no Replacement credits tab; Account has Password / Notifications / Two-factor only; Settings and Claims settings have no "Super Admin approval of disbursement batches" switch; Reports catalogue has no Replacement leave report.
- `/approvals/claims/CL-2026-00009` → APPLY LATE OVERRIDE opens the override dialog on the claim with SMP-06 filled in (line already overridden in 3.29); cancelled, nothing changed.
- CT-D-19 fixed: `/audit` Action = Reveal, search "SMP-03" → the 08/12/2026 08:02:54 entry, shown as "employee SMP-03" (older rows resolved from the record; new rows store the employee no.).
- CT-D-20 (Low, template preview sample subject) closed without fix — templates screen hidden by D40.
