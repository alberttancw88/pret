# PRET R1.0 — browser click-through checklist (GATE 3)

**Work item:** W3-001 · **Author:** QA · **Status:** EMP, MGR, ADM and section 5 **run by the Delivery Lead on 07–08/12/2026** (v0.2.16, production build on localhost against pret-dev). Step-by-step results: `docs/qa/click-through-results-2026-12.md`. Section 4 (SA) **PENDING — Albert**.
**Site:** https://pret-zeta.vercel.app (pret-dev database) · **Build:** v0.2.14

## How to use
- Logins (synthetic, approved by Albert): **EMP = SMP-04** (no reportees) · **MGR = SMP-03** (1 reportee) · **ADM = SMP-01** (2 reportees, role ADM). **SA = Albert only**; steps marked **[SA-ALBERT]** cannot be done by anyone else.
- Run each step at **D = 1280 px** and **P = 360 px** unless the Viewport column says one. Record Pass / Fail / N/A and a screenshot for any Fail. Log failures in `gate-3-qa-signoff.md` under "Click-through results".
- Everything done in the browser changes pret-dev data. Use **only SMP-xx records**. Where a step creates data, it says CLEANUP. Never open INT-001's record.
- "Not found or no access" = the standard G8 page. A hidden nav item does not count as a pass: where a step says **URL**, type the URL directly.
- Dates must read dd/mm/yyyy, money RM 1,234.56 (2 dp), times Malaysia time. Treat any other format on any screen as a defect.
- Result column: fill in **P / F / N/A**.

Legend for the Role column: EMP, MGR, ADM, SA. Seed facts used (from `supabase/seed.sql`): SMP-03 has an approved past AL and an approved replacement credit and a New claim (taxi + mileage 42.5 km = RM 21.25); SMP-04 has a pending AL and a Submitted office-supplies claim with SST; SMP-05 has a Submitted medical claim and a pending UL; SMP-01 and SMP-08 have Approved claims awaiting a batch; SMP-07 has a Rejected parking claim.

---

## 0. All roles — shell and global (run once per role at both viewports)

| # | Role | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|---|
| 0.1 | any | D, P | `/login` | Open signed out | Sunrise login card, PRET logo, no left nav, no horizontal scroll at 360 px | |
| 0.2 | any | D, P | `/login` | Sign in with a wrong password 3 times, then correct | Generic error message (no hint which field is wrong); correct login succeeds unless locked (lockout threshold per settings); no stack trace | |
| 0.3 | any | D | `/home` | After login, inspect shell | Left nav (collapsible), top bar with bell and role chip; role chip text = Employee / Manager / Admin | |
| 0.4 | any | P | `/home` | Inspect shell | Bottom bar with 4–5 destinations, hamburger/drawer for rest; no horizontal page scroll; tap targets ≥ 44 px | |
| 0.5 | any | D, P | `/does-not-exist` | Type URL | Not-found page inside the shell, link back Home; no stack trace | |
| 0.6 | any | D | bell | Click bell | Panel lists latest notifications with dd/mm/yyyy dates; "View all" opens `/notifications` | |
| 0.7 | any | D | `/notifications` | Open; mark one read; filter Unread | Unread dot clears; count on the bell drops by 1; filter works | |
| 0.8 | any | D | `/account` | Open Password tab, then Notifications | Tabs per role; **no Delegation tab for any role** (D40); ADM/SA also Two-factor | |
| 0.9 | any | D | `/account` | Change password using a 6-char password | Rejected with the password-rule message (min length per policy) | |
| 0.10 | any | D | `/privacy-notice` | Open | Page loads (current notice or "not yet published" message) | |
| 0.11 | any | D | top bar | Sign out, then press browser Back | Lands on `/login`; Back does not show a signed-in page | |
| 0.12 | any | D | any signed-in URL | Sign out, paste a signed-in URL (e.g. `/my/leave`) | Redirects to `/login` | |
| 0.13 | any | D, P | `/directory` | Search "Sample"; open a colleague | Directory shows name, position, department, work contact only; no MyKad, bank, salary, DOB | |
| 0.14 | any | D | `/org-chart` | Type the URL | Not found (D40 — org chart hidden in R1.0) | |
| 0.15 | any | P | `/manifest.webmanifest` | Open | JSON manifest, name PRET | |

## 1. EMP = SMP-04

### 1A. Navigation and own data
| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 1.1 | D | left nav | Expand every group | Only: Home, My Leave, My Claims, My Profile, Directory. **No** Approvals, My Team, Dashboard, Employees, Leave admin, Claims admin, Organisation, Reports, Users, Settings | |
| 1.2 | D, P | `/home` | View | Greeting, leave balance cards, pending items, own claims summary; no "Team" panel | |
| 1.3 | D, P | `/my/leave/balances` | View | One card per leave type with Entitled / Taken / Pending / Balance, days to 1 dp, dd/mm/yyyy dates | |
| 1.4 | D | `/my/leave/balances/AL` (or the type's code from a card) | Click VIEW LEDGER on AL | Ledger rows with dates, type, +/- days, running balance | |
| 1.5 | D, P | `/my/leave` | View | List with the pending AL, status chip, search box, filters, pagination, EXPORT .CSV | |
| 1.6 | D | `/my/leave` | Export CSV | Downloads only SMP-04's rows, dates dd/mm/yyyy | |
| 1.7 | D, P | `/my/holidays` | Open; change Year | Public holidays for SMP-04's state, dates dd/mm/yyyy, weekday shown | |
| 1.8 | D, P | `/leave/calendar` | Open month view | Own leave with type; **colleagues' leave shows without leave type** (US-ADMIN-020) | |
| 1.9 | D | `/my/claims` | View | Own claims only (the Submitted office-supplies claim), limit-utilisation panel with RM 1,234.56 style amounts; search/filter/pagination/CSV | |
| 1.10 | D | `/my/profile` | Open every tab | Personal, Contact, Emergency, Family, Employment etc. as allowed; **no** HR notes, audit history, employer flags | |
| 1.11 | D | `/my/profile` | Open Personal; MyKad shown masked (e.g. 900101-**-****) ; click reveal on own MyKad | Own MyKad is shown **in full** (no mask, no reason prompt, no log — user stories: "own MyKad in full"). *Corrected 08/12/2026; the earlier "masked" expectation was wrong.* | P |
| 1.12 | D | `/my/documents` | Open | Own documents only; empty state if none | |
| 1.13 | D | `/my/data-export` | Request a download of own data | File produced; contains only SMP-04 data; warning text "keep it safe" shown | |

### 1B. Apply leave (US-LEAVE-008…013, US-PORTAL-005)
| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 1.20 | P | `/my/leave/apply` | Select Annual Leave, pick start and end 3 working days next week | Preview card shows days = 3.0, balance after = balance − 3, no horizontal scroll, date field shows dd/mm/yyyy | |
| 1.21 | P | same | Choose range spanning a weekend | Weekend/rest days not counted; preview says number of working days | |
| 1.22 | P | same | Choose a single date and Half day, AM then PM | Days = 0.5; multi-day range cannot start with AM (message) | |
| 1.23 | P | same | Choose range covering a public holiday of own state | Holiday excluded from count | |
| 1.24 | P | same | Choose dates overlapping the existing pending AL | Blocked with overlap message naming the application | |
| 1.25 | P | same | Request more days than the balance | Blocked "not enough balance" | |
| 1.26 | P | same | Select Sick Leave without attaching an MC | Blocked "Medical certificate required" | |
| 1.27 | P | same | Select Maternity Leave (SMP-04 is female; check eligibility) | Eligible only if rules met; if shown, end date auto = start + 97 and read-only | |
| 1.28 | P | same | Submit a valid AL (3 days, far future) | Success toast, reference LV-yyyy-nnnnn, status Pending L1, routed to the direct manager | |
| 1.29 | D | `/my/leave/{ref}` | Open the new application | Detail with status timeline; WITHDRAW button visible | |
| 1.30 | D | same | WITHDRAW with confirm | Status Withdrawn; balance restored; **CLEANUP done** | |
| 1.31 | D | `/my/leave/credits/new` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* Replacement credits are hidden; the URL answers not found. | n/a |
| 1.32 | D | `/my/leave/{ref of another employee}` | URL with an SMP-03 reference (take it from the MGR session) | Not found or no access | |

### 1C. Claims (US-CLAIM-005…011, US-PORTAL-006)
| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 1.40 | P | `/my/claims/new` | Add a Medical line RM 350.00 (limit RM 300 per transaction, Block) | Inline limit chip "Exceeds RM 300.00 per transaction"; SUBMIT disabled or blocked | |
| 1.41 | P | same | Add a line without a receipt, press SUBMIT | Blocked "Attach the receipt." | |
| 1.42 | P | same | Add a Mileage line 20 km | Amount computed RM 10.00 at RM 0.50/km, read-only | |
| 1.43 | P | same | Add a line dated > 60 days ago | Warning "Older than 60 days — Admin override required"; submit blocked | |
| 1.44 | P | same | Add a line with a receipt photo from the device (file chooser/camera) | Upload completes; thumbnail shown; phone photo > 2 MB re-encoded | |
| 1.45 | P | same | Save as New, reopen from list | Claim CL-yyyy-nnnnn status New, editable | |
| 1.46 | P | same | Submit a valid claim (Parking RM 20, receipt) | Status Submitted; routed to the direct manager; fields locked | |
| 1.47 | D | `/my/claims/{no}` | Click WITHDRAW on the Submitted claim | Status Withdrawn, task closed; **CLEANUP done** | |
| 1.48 | D | `/my/claims/{no}/edit` for a Submitted claim | URL | Blocked or redirected (cannot edit once submitted) | |
| 1.49 | D | `/my/claims/{no of SMP-03's claim}` | URL | Not found or no access | |

### 1D. Change requests and access denials (US-EMP-006, 017, US-ADMIN-020)
| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 1.50 | D, P | `/my/profile` | Edit mobile number and emergency contact directly | Saves immediately (self-update fields); dd/mm/yyyy shown | |
| 1.51 | D | `/my/profile/change-requests/new` | Request a bank-details change (synthetic bank/account, upload a dummy PDF) | Request created, status Pending; shows in `/my/profile/change-requests` | |
| 1.52 | D | change request detail | View | Account number masked; cannot self-approve | |
| 1.53 | D | **URL** `/dashboard` | Type | Not found / no access (no admin data) | |
| 1.54 | D | **URL** `/employees` | Type | Not found / no access | |
| 1.55 | D | **URL** `/employees/SMP-03` | Type | Not found / no access | |
| 1.56 | D | **URL** `/approvals` | Type | Not found / no access | |
| 1.57 | D | **URL** `/team` | Type | Not found / no access | |
| 1.58 | D | **URL** `/leave/applications`, `/claims`, `/users`, `/audit`, `/settings`, `/organisation/company`, `/reports/leave-balances`, `/notifications/log` | Type each | Each: not found / no access; no data flash before the denial | |
| 1.59 | D | **URL** `/reports` | Type | Catalogue with a single card (Leave report by individual); no other reports | |

## 2. MGR = SMP-03 (1 reportee). Repeat every EMP step 1.2–1.59 first for own data, then:

| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 2.1 | D | left nav | Expand | Adds Approvals (with badge) and My Team (Team members, Team leave, Team balances, Team claims, Team reports). Still **no** Employees / Leave admin / Claims admin / Organisation / Users / Settings | |
| 2.2 | D, P | `/home` | View | Manager panel: pending approvals count, who is away this week | |
| 2.3 | D, P | `/team` | View | Exactly the one reportee (plus indirect reportees if any); search, filter, pagination | |
| 2.4 | D | `/team/{reportee no}` | Open | Limited profile: name, gender, work contact, emergency contacts, limited employment fields. **No** MyKad, bank, family, statutory, religion, OKU, documents, salary | |
| 2.5 | D | `/team/leave` | View | Reportee's applications with leave type; CSV export has only reportee rows | |
| 2.6 | D | `/team/balances` | View | Reportee balances only; no ledger links beyond balances | |
| 2.7 | D | `/team/claims` | View | Reportee claims; amounts RM 1,234.56; no bank info | |
| 2.8 | D | **URL** `/team/SMP-04` (not a reportee — *corrected 08/12/2026: SMP-05 **is** SMP-03's reportee*) | Type | Not found / no access | P |
| 2.9 | D | **URL** `/employees/{reportee no}` | Type | Not found / no access (profile only via /team) | |
| 2.10 | D | `/approvals` | Open; tabs Leave, Cancellations, Claims | Only reportee's items; counts match the badge; **no Replacement credits tab** (D40) | |
| 2.11 | D | `/approvals/leave/{ref}` | Open a pending item (the reportee's; if none, ask ADM session to create one for the reportee via apply-on-behalf, CLEANUP afterwards) | Balance, overlaps, trail, APPROVE / REJECT | |
| 2.12 | D | same | REJECT with an empty reason | Blocked; reason required | |
| 2.13 | D | same | APPROVE | Moves to L2 (Any Admin) or Approved per workflow; N-01 to the next-level approvers. N-02 goes to the employee only on **final** approval (PRD §notifications). *Corrected 08/12/2026.* | P |
| 2.14 | D | `/approvals/claims/{no}` | Open a reportee's Submitted claim | Lines, receipt viewer opens the image, limit/duplicate flags, APPROVE / REJECT; reject needs ≥ 5 chars | |
| 2.15 | D | `/approvals` | Select 2 items, bulk APPROVE | Per-item result list; failures shown individually | |
| 2.16 | D | `/approvals/leave/{own ref}` (SMP-03's own application, take from `/my/leave`) | URL | No approve/reject controls (no self-approval) | |
| 2.17 | D | `/my/claims/{own Submitted claim}` | Look for approval controls | None for own claim | |
| 2.18 | D | `/account` Delegation tab | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* | n/a |
| 2.19 | D | `/reports` | Open catalogue | Team reports only (e.g. Probation due, Leave balances, Who's on leave) scoped to reportees | |
| 2.20 | D | **URL** `/reports/employee-master` or any admin-only report slug (from `/reports` for ADM) | Type | Not found / no access | |
| 2.21 | P | `/approvals` | Approve from the phone | Row action reachable with one thumb; dialog is a bottom sheet; no horizontal scroll | |
| 2.22 | D | **URL** `/leave/applications`, `/claims`, `/claims/batches`, `/dashboard`, `/users` | Type | Not found / no access | |

## 3. ADM = SMP-01 (2 reportees; Admin)

| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 3.1 | D | left nav | Expand all | Dashboard, My (own) menus, Approvals, My Team, Employees, Leave, Claims, Organisation, Reports, Users & access (employee users only; **no** "Invite external administrator"), Privacy & logs (Privacy notice, DSR, Notification log), Settings. **No** Audit & access log / Access review / Breach / Retention / Templates (SA only) | |
| 3.2 | D, P | `/dashboard` | View | HR panel and claims panel; tiles open filtered lists; values RM 1,234.56; failed tile shows Retry not a crash | |
| 3.3 | D | `/employees` | View | Columns per PRD §5.7, active only, 25 per page "1–25 of N"; search "SMP-03"; filters; CLEAR | |
| 3.4 | D | `/employees` | Export CSV (filtered) | All pages of the filtered set; **no** NRIC, bank, religion, OKU, family columns | |
| 3.5 | D | `/employees/SMP-03` | Open every tab | 15 tabs per S-EM-03; MyKad and bank **masked** | |
| 3.6 | D | same, Personal | Click reveal on MyKad | Dialog asks for a reason (chosen from a list: Statutory submission / Payroll / Bank verification / Employee request / Other — *corrected 08/12/2026*); after the reason the value shows; **log entry created** (verify later as SA) | P |
| 3.7 | D | same, Bank | Edit bank details with a synthetic account, upload proof | Name-match check, fraud alert/warning text, saved masked | |
| 3.8 | D | `/employees/SMP-01` (own record) | Try to edit own sensitive fields (bank, MyKad, statutory) | Edit unavailable or refused with "You can't do this on your own record" (US-EMP-027) | |
| 3.9 | D | `/employees/new` | Create SMP-QA1 "Sample QA One" with a synthetic MyKad (e.g. 900101-14-5678 style, check digit rules) | Stepper 1–N; MyKad derives DOB and gender; duplicate MyKad blocked; employee no. auto; CLEANUP: set status inactive / note for Delivery Lead | |
| 3.10 | D | same | Enter an invalid MyKad (wrong length) | Field error; cannot proceed | |
| 3.11 | D | `/employees/SMP-03` Employment | Change the manager so a reporting loop would result (set SMP-03's manager to its own reportee) | Refused: loop / own manager rule | |
| 3.12 | D | `/employees/change-requests` | Open SMP-04's pending bank change request (from step 1.51) | Review page shows before/after, account masked unless revealed; APPROVE / REJECT | |
| 3.13 | D | `/employees/change-requests/{no}` | Approve a change request raised by ADM themselves (create one as SMP-01 first via `/my/profile/change-requests/new`) | No approve control for own request | |
| 3.14 | D | `/employees/bulk-update` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* Passed 14/12/2026 before it was hidden. | n/a |
| 3.15 | D | `/leave/applications` | View | All applications; MC filter; bulk approve/decline; search/filter/pagination/CSV | |
| 3.16 | D | `/leave/apply-on-behalf` | Apply AL for SMP-05 with reason < 10 chars | Blocked: reason ≥ 10 chars | |
| 3.17 | D | same | Apply Sick Leave on behalf for SMP-05 dated 10 days back | Allowed for Admin, flagged back-dated | |
| 3.18 | D | `/leave/balances` | View as at today; group by department | Totals correct; CSV | |
| 3.19 | D | `/leave/adjustments` | Adjust SMP-05 +1.5 days with reason ≥ 10 chars | Ledger row added; N-10 notification to SMP-05; **CLEANUP** with −1.5 adjustment | |
| 3.20 | D | same | Adjust SMP-01's own balance | Refused (no self-adjustment) | |
| 3.21 | D | `/leave/ledger` | Open | Ledger rows read-only; no edit/delete controls | |
| 3.22 | D | `/leave/setup/types` | Edit Maternity to 60 days | Blocked: below Employment Act minimum (only SA can override with a reason) | |
| 3.23 | D | `/leave/setup/bands` | Set Sick band 10 days for 0–2 years | Blocked (statutory min 14) | |
| 3.24 | D | `/leave/year-end` | Open | Inside the 01/12–31/01 window the roll-over is offered but blocked until the next year's holiday calendar is published; outside the window it is refused. *Updated 08/12/2026 (run date is inside the window).* | P |
| 3.25 | D | `/leave/delegations` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* | n/a |
| 3.26 | D | `/claims` | View | KPI strip (counts + RM totals), header/line toggle, filters, CSV, XLSX | |
| 3.27 | D | `/approvals/claims/{no of SMP-01's own Approved claim}` | View as ADM | No approve/cancel on own claim | |
| 3.28 | D | `/claims/new-on-behalf` | Submit a claim for SMP-08 | Created on behalf; SMP-08 sees it; ADM cannot approve it | |
| 3.29 | D | `/approvals/claims/{no}` of another employee's New claim with a >60-day line | APPLY LATE OVERRIDE on the claim | Dialog opens with the employee filled in; reason ≥ 10 chars required; line flagged "Late (override)". (D40: the separate Late overrides list is hidden.) | |
| 3.30 | D | `/claims/batches/new` | Create a month-end batch from the two Approved claims (include SMP-08 only if SMP-01 should not prepare their own claim; note whether SMP-01 own claim is allowed) | Batch PB-yyyy-nnn Draft; totals to the sen; **CLEANUP: cancel the batch** | |
| 3.31 | D | `/claims/batches/{no}/payment-list` | Open | Full account numbers visible to ADM with "Viewing is logged" note; masked everywhere else | |
| 3.32 | D | batch detail | Generate outputs (HLB list .xlsx/PDF, AutoCount .xlsx) | Totals check passes; files download; amounts RM with 2 dp, dates dd/mm/yyyy | |
| 3.33 | D | batch detail | MARK DISBURSED with a future date | Refused (today or earlier) | |
| 3.34 | D | `/claims/setup/categories` | List and open a category | 20 categories; limits tab; mileage categories at RM 0.500/km | |
| 3.35 | D | `/claims/setup/settings` | Open | Batch-approval setting is read-only for ADM (SA only) | |
| 3.36 | D | `/organisation/company` | Edit | Legal name and statutory numbers read-only for ADM; other fields editable | |
| 3.37 | D | `/organisation/holidays` | View, add a company holiday, then remove | Published calendar recount N-06 for affected leave; **CLEANUP** || Deferred by Albert 15/12 (recount check after the calendar is published) |
| 3.38 | D | `/organisation/reporting-lines` | View tree; reassign reportees | Loop prevented | |
| 3.39 | D | `/reports` | Open each of the catalogue's reports with defaults (Employee master, Headcount, Joiners & leavers, Probation due, Data completeness, Leave balances, Leave transactions, Who's on leave, Unpaid leave, Sick & hospitalisation, Replacement leave, Carry-forward, Claims detail, Claims summary, Approved-not-disbursed, Batches, Tax treatment, Payroll-input pack, Leave by individual) | Each loads without error; column set per wireframe; dd/mm/yyyy and RM; EXPORT .XLSX and PRINT/PDF work; sensitive report (Sick utilisation) marked and access-logged | |
| 3.40 | D | `/reports/payroll-input` | Pick the current month | Pack with sheets; Reversal badge where applicable; "no claims" note when empty | |
| 3.41 | D | `/users` | View | Only employee users **without** privileged roles plus own row (not the SA, not external admins) | |
| 3.42 | D | `/users/new?type=employee` | Invite an employee user | Allowed; no role selector shown | |
| 3.43 | D | **URL** `/users/new?type=external` | Type | Not found / no access | |
| 3.44 | D | `/users/{id}` (own) | Try to change own roles or disable self | Refused / controls absent | |
| 3.45 | D | `/users/roles` | View | Role permission reference, read-only | |
| 3.46 | D | **URL** `/audit`, `/audit/access-review`, `/notifications/templates` | Type | Not found / no access (SA only) | |
| 3.47 | D | **URL** `/privacy/dsr`, `/privacy/incidents`, `/privacy/retention` | Type; also click the nav item | **Expected per inventory: pages exist. Actual (QA-D-02): not found.** Record result | |
| 3.48 | D | left nav | Click "Imports" items | **Expected: Import data. Actual (QA-D-02): `/admin/imports` not found** (W2-008 not built). Record result | |
| 3.49 | D | `/privacy/notice` | Publish a new notice version (draft text) | Appears in history; visible to all at `/privacy-notice`; **CLEANUP** if possible || Skipped by Albert 15/12 |
| 3.50 | D | `/notifications/log` | View | Delivery statuses; email banner shows "restricted/not configured" (D36); no email actually sent | |
| 3.51 | D | `/settings` | View | Operating settings editable; SA-only control settings read-only | |
| 3.52 | D | `/settings` | Change idle time-out or MFA flags | Refused or read-only for ADM | |
| 3.53 | P | `/dashboard`, `/employees`, `/leave/applications`, `/claims` | View at 360 px | Lists become cards or scroll inside their own container; filter in a bottom sheet; no page-level horizontal scroll | |
| 3.54 | D | any list | Header sort, rows-per-page 10/25/50/100, CLEAR | Works; "1–25 of N" accurate | |
| 3.55 | D | all CSV/XLSX downloads from steps above | Open file | dd/mm/yyyy dates; RM with 2 dp; no MyKad/bank in lists; header row correct; Malay characters intact | |
| 3.56 | D | **URL** each D40-hidden route (`src/lib/r10-scope.ts`) | Type | Each: not found, for every role; core routes still open | |

## 4. SA only — **[SA-ALBERT]** (Albert's login; nothing here can be done with the test logins)

> **D40 (14/12/2026):** Albert asked to keep PRET simple and not overscope. Steps for screens hidden in Release 1.0 are marked removed; edge-case steps are dropped from the R1.0 run.

| # | Viewport | Route | Action | Expected | Result |
|---|---|---|---|---|---|
| 4.1 | D | left nav | Expand | Everything ADM has plus Audit & access log, Privacy notice, Notification log; Users & access includes "Invite external administrator". **Not shown (D40):** Access review, Notification templates, Replacement credits, Delegations, Entitlement overrides, Approval workflows, Bulk entry, Late overrides, Bulk update, Grades, Work locations, Cost centres, Employee groups, Org chart | |
| 4.2 | D | `/audit` | Filter by SMP-03 and by action "reveal" | Entry for step 3.6 (ADM revealed MyKad) with actor, reason, time dd/mm/yyyy HH:mm in Malaysia time; entry detail dialog shows before/after with sensitive values masked | |
| 4.3 | D | `/audit` | Try to edit/delete a log row | No such control; audit is append-only | |
| 4.4 | D | `/audit/access-review` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* Passed 14/12/2026 before it was hidden. | n/a |
| 4.5 | D | `/users` | View | All users, incl. SA and external admins | |
| 4.6 | D | `/users/{SMP-01 user id}` | Disable then re-enable SMP-01 (or SMP-04) test login; check login | Disabled user cannot sign in; session ends on next request; **CLEANUP: re-enable** | PASS 15/12 (SMP-04; re-enabled) |
| 4.7 | D | same | Grant a role to Albert's own account | Refused (no self-grant) | PASS 15/12 |
| 4.8 | D | same | — | *Dropped from the R1.0 run (D40 — edge case; role grants are covered by 4.6/4.7 and 3.42).* | n/a |
| 4.9 | D | `/users/new?type=external` | Create an external administrator (use a dummy `@example.invalid` address; do not send) | Created without sending email (D36); no EMP/MGR roles possible | PASS 15/12 (qa-external-4-9@example.invalid; remove before go-live) |
| 4.10 | D | `/leave/setup/types` | — | *Dropped from the R1.0 run (D40 — the statutory floor block is covered by 3.22).* | n/a |
| 4.11 | D | `/claims/setup/settings` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* Super Admin batch approval stays off; the switch is hidden. | n/a |
| 4.12 | D | `/settings` | Review sign-in security (MFA required for privileged roles, idle time-out, lockout) | Record current values; **D32: MFA is OFF on pret-dev — must be ON for production** | |
| 4.13 | D | `/organisation/company` | — | *Dropped from the R1.0 run (D40 — SA-only edit already shown read-only for ADM in 3.36).* | n/a |
| 4.14 | D | `/notifications/templates` | — | *Removed by D40 (hidden in R1.0, 14/12/2026).* Templates keep their defaults; PDPA-safe wording passed 14/12/2026 before hiding. | n/a |
| 4.15 | D | `/privacy/dsr`, `/privacy/incidents`, `/privacy/retention` | Open | **Expected per inventory: pages exist. Actual (QA-D-02): not found.** | |
| 4.16 | D | MFA | Sign in with MFA on a privileged account (when D32 is reversed) | TOTP enrolment, verify, aal2 session; admin screens refused at aal1 | |

## 5. Cross-cutting formatting sweep (any role; take ten screenshots)

| # | Viewport | Action | Expected | Result |
|---|---|---|---|---|
| 5.1 | D, P | Scan every screen visited | Every date dd/mm/yyyy (never 2026-11-29, 11/29/2026, 29 Nov 2026 in tables); times HH:mm Malaysia time | |
| 5.2 | D, P | Scan every amount | RM 1,234.56 with thousands separator and 2 dp; negative amounts clearly marked; no "$" or "MYR" | |
| 5.3 | D | Open `/my/data-export` request list | Request time shows Malaysia time (QA-D-04 expects browser time zone — record difference if your PC is not in KL) | |
| 5.4 | D, P | Keyboard: Tab through the login form and one form | Visible focus ring, logical order, Enter submits | |
| 5.5 | D, P | Error states: disconnect network, press a Save | Readable error message, no crash page | |
| 5.6 | P | Rotate 360 px forms | No clipped fields; bottom bar does not cover buttons | |

## 6. Results summary (Delivery Lead, 07–08/12/2026, v0.2.16)

| Role | Steps run | Pass | Fail | N/A | Defects raised |
|---|---|---|---|---|---|
| EMP (sections 0–1, 61 steps) | 59 (1.6, 1.27 not run) | 56 | 2 (0.7, 1.7) | 1 (1.23) | CT-D-01 to CT-D-09 |
| MGR (section 2, 22 steps) | 22 | 18 (+3 partial: 2.14, 2.15, 2.21) | 1 (2.6) | 0 | CT-D-10 |
| ADM (section 3, 55 steps) | 43 (12 not run) | 37 (+2 partial: 3.9, 3.32) | 2 (3.21, 3.46) + 2 known gaps (3.47, 3.48 = QA-D-02) | 0 | CT-D-11 to CT-D-14 |
| Cross-role (section 5, 6 steps) | 4 (5.3, 5.5 not run) | 2 (+2 partial: 5.4, 5.6) | 0 | 0 | — |
| SA (Albert) | PENDING | | | | |

Not run: 1.6, 1.27; 3.4, 3.7, 3.13, 3.14, 3.18, 3.28, 3.29, 3.37, 3.42, 3.49, 3.54, 3.55; 5.3, 5.5.
Defect details: `docs/qa/gate-3-qa-signoff.md` §3a. **All 14 fixed in W3-004 (v0.2.17); 0.7, 1.7, 2.6 and 2.14 re-run 14/12/2026 and pass.** Step notes: `docs/qa/click-through-results-2026-12.md`.
