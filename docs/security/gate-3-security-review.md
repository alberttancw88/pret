# W3-001 — GATE 3 Security & Compliance Review of PRET Release 1.0

**Reviewer:** `security-engineer` · **Date:** 29/11/2026 · **Build under review:** v0.2.14 (`139e599`) on `pret-dev` (Supabase ref `uylqqcuozlunyyytghgi`) and https://pret-zeta.vercel.app
**Brief:** `docs/build/W3-001-gate3-brief.md` §4 · **Agent definition:** `.claude/agents/security-engineer.md`

This one file holds all four parts of the security lane: the access-control audit (§3), the findings (§4), the PDPA review (§5) and the sign-off (§6), followed by the pre-production checklist (§7).

---

## 1. Verdict

**SHIP WITH CONDITIONS.** R1.0 can pass GATE 3 into Wave 4, but no real employee data goes in until every item marked **"before real data"** in §7 is closed.

Database-level access control is strong and was proven, not just read:
- RLS is enabled **and forced** on all 106 tables.
- Every insert/update policy has a `WITH CHECK`, and there are no `FOR ALL` or `public`/`anon` policies.
- Managers get zero rows from personal, bank, religion/OKU, family and statutory tables.
- No-self-approval is enforced in the database.
- The audit tables are append-only for every login role, `postgres` and `service_role` included.
- Identifiers are AES-256-GCM encrypted, and every reveal is logged before decryption.
- The Data API serves no data.

There are **no Critical findings**. Two **High** findings must be fixed or formally accepted before real data:
- **H1:** the sign-in lockout can be bypassed. Supabase Auth has no CAPTCHA, and a locked account still works on every request.
- **H2:** the web tier connects with a database role that can bypass RLS, alter tables and take over the audit role.

## 2. Method and evidence

| Check | How | Result |
|-------|-----|--------|
| 7 SQL role-matrix suites | `run.cjs` against pret-dev (each rolls back) | **659 / 659 pass** (86 · 91 · 90 · 130 · 116 · 73 · 73) |
| Policy lint (rls §12) | `pg_class` / `pg_policies` catalog queries | 106/106 tables RLS enabled + forced; 0 insert/update policies without `WITH CHECK`; 0 `FOR ALL`; 0 policies to `public`/`anon`; the only T2–T4 policy touching a manager helper is `probation_rec_insert` (intended) |
| Definer lint (rls §12) | `pg_proc` where `prosecdef` | 259 SECURITY DEFINER functions. **All** pin `search_path=""`; **none** executable by `anon` or `PUBLIC`; trigger functions not executable by `authenticated`; 115 are callable by `authenticated` (bodies of the id-taking ones reviewed) |
| Extra live probes | Scratchpad suite: synthetic SECT-* fixtures, one transaction, **rolled back** | Results quoted as P1–P16 below |
| Data API probe | HTTP to pret-dev with the publishable key | REST and GraphQL: `503 PGRST002` (no schema cache), no data; anon Storage bucket list `[]`; `disable_signup: true`, only the email provider is on |
| CAPTCHA probe | One direct `POST /auth/v1/token?grant_type=password` for a non-existent `example.invalid` address | `400 invalid_credentials` with **no CAPTCHA required** |
| Live headers | `GET /login` on Vercel | Only HSTS (Vercel). No CSP, XFO, XCTO, Referrer-Policy or Permissions-Policy; `x-powered-by: Next.js` |
| Server Actions | Script over all `'use server'` modules | Every exported action goes through `runAction`/`authorize`/`requireUser` (or a local wrapper that does), apart from the public auth actions |
| Routes | Scan of every `page.tsx` in `(admin)` and `(portal)` | All call `requireUser([...])` or `denyAccess`; the only exception is the catch-all 404 page |
| Secrets in git | Pattern scan of the full `git log -p --all` (JWT, `sb_secret_`, `sb_publishable_`, postgres URL with password, Resend, private keys, GitHub/AWS tokens, long hex keys, `*SECRET*=`) | **0 hits.** Only `.env.example` is tracked, and all its values are empty. `.gitignore` covers `.env*`, `private/`, `info-blank.txt` and Albert's personal folder |
| Dependencies | `npm audit --omit=dev` | 1 high (`postcss` via `next`), 3 moderate (`uuid` via `exceljs`); see L7 |

**Data-handling notes:**
- No INT-001 personal data was read.
- Personal fields of the Delivery Lead's three QA logins were not read.
- `info-blank.txt`, `.env.local` values and `private/` were not read; the CA path was only passed to the runner.
- The probes used `example.invalid` fixtures and were rolled back.

**Not verified** (no access from this session, or needs a signed-in browser):
- `get_advisors`: the Supabase MCP tools were not available to me. The equivalent lints were replicated in SQL (RLS, definer `search_path`, extensions schema, security-definer views: none).
- Supabase Auth dashboard settings: password minimum length, reset-link expiry, refresh-token rotation, rate limits. CAPTCHA was shown to be absent.
- Vercel environment values: which DB role `DATABASE_URL` uses, `CRON_SECRET`, `PRET_APP_URL`.
- End-to-end Storage upload/download through the Storage API, and browser click-through per role.
- Key escrow (D19: Albert's offline copy of `PRET_FIELD_KEY_V1`).

## 3. Access-control audit (table by table, bucket by bucket)

Legend: ✅ enforced in the database (RLS / trigger / definer re-check), proven by the suites or by my probes · ⚠ gap (see finding).

| Area / tables | EMP → another employee | MGR beyond / into reportees | ADM own record | Sensitive columns at DB level |
|---|---|---|---|---|
| `employees`, `employee_job_history`, `employee_separations`, `employee_emergency_contacts` (T1) | ✅ 0 rows (P14) | ✅ team only (`can_see_team_row` = self / ADM / closure / open task) | ✅ job change on own record blocked by cascade guard (P4 `PRET-SELF-002`); own separation blocked (P5 `PRET-SELF-001`) | Self-edit trigger allows only preferred name, mobile, photo |
| `employee_personal` (MyKad enc, DOB, address) T2 | ✅ | ✅ 0 rows (P13) | ✅ self-edit trigger limits own columns | `nric_enc` AES-GCM + `_last4` + HMAC `_bidx`; reveal logged first (`revealEmployeeValue`, `revealMyValue`, `revealChangeRequestValue`) |
| `employee_sensitive` (religion/OKU) T4 | ✅ self only | ✅ 0 rows | ✅ via `read_/write_employee_sensitive` (logged, not own) | No HR SELECT policy; definer reads write `audit.access_log` in the same transaction |
| Family, statutory, bank (`employee_spouses`, `_children`, `_marital_history`, `_statutory_profiles`, `_statutory_employer_flags`, `employee_bank_accounts`) | ✅ | ✅ 0 rows (P13) | ✅ policies carry `employee_id IS DISTINCT FROM current_employee_id()` + self-edit trigger | Bank/ASNB/spouse/child MyKad encrypted; HLB list decrypts only after `payment_list_view` logs |
| `hr_notes`, `hr_note_revisions` (T3) | ✅ | ✅ | ⚠ **M1**: own notes readable (P1), insertable (P2), editable (`updateHrNote`), visible in the trail (P10) | — |
| `employee_hr_private`, `employee_separation_details`, `probation_recommendations` (T3) | ✅ | ✅ (probation: only the recommender's own rows) | ⚠ **M1**: own rows readable; `employee_hr_private` own update succeeded (P3) | — |
| `employee_documents` + `files` (employee-files bucket) | ✅ own visible docs only; HR-only categories never shown to the employee | ✅ | ⚠ **M1**: own medical/disciplinary documents readable; `updateDocument` / `setDocumentActive` lack the own-record check that `createDocument` has | Download needs a 2-minute grant whose insert is logged by trigger, then a 60 s signed URL |
| Leave (`leave_applications`, days, ledger, files) | ✅ (P14) | ✅ team; MC attachments only while an open task is the manager's | ✅ ledger adjustments / overrides `not own` | MC download logged via grant trigger |
| Claims, disbursement, export files | ✅ | ✅ team; receipts only for reportees / open tasks | ✅ `chk_not_self_decision`, `decide_task` refuses own | Payment list decrypt logged ('reveal' / 'export') |
| Change requests (+ items, files) | ✅ self; cancel-only (`tg_cr_guard`) | ✅ none | ✅ `decide_change_request` refuses own | CR values encrypted; reveal logged |
| `app_users`, `user_roles`, `user_invitations` | ✅ own row | ✅ | ✅ cannot change own access (`tg_app_users_guard`); only SA grants roles, never to self | Login email locked after acceptance |
| `audit.audit_log`, `audit.access_log`, `audit.daily_seals` | ✅ no rights | ✅ | ADM reads a per-employee subset via `audit.employee_trail` (F-EMP-21/28; see I1); SA full | No INSERT/UPDATE/DELETE/TRUNCATE for `authenticated`, `service_role` or `postgres`, plus append-only triggers (P15) |
| `security_settings`, `login_events`, `app_sessions`, `access_reviews` | ✅ | ✅ | read ADM / write SA | — |
| `private.*` (doc counters, key versions, rate limits) | ✅ no grants | ✅ | ✅ | — |
| **Storage**: 7 buckets (`employee-files`, `leave-files`, `claim-files`, `cr-files`, `generated`, `imports`, `company`) | All **private**; 10 MB limit; MIME allow-lists | | | INSERT only to a pre-registered `pending_upload` intent created by the caller and not yet expired; SELECT only with a live grant (or photo/logo/notice); **no UPDATE/DELETE policy**; magic bytes sniffed on confirm |

**Self-approval (FR-G-16):** 35 self-action tests pass (`PRET-SELF-001` / `chk_not_self_decision`).

**Live revocation:** `current_app_user_id()` checks status and the access window on every statement, so disable/expiry applies on the next request. The exception is lockout (H1).

## 4. Findings

### Critical
None.

### High

**H1 — Lockout can be bypassed; a locked account keeps working; no CAPTCHA on Supabase Auth** · *Confirmed*
- **Where:**
  - `src/server/actions/auth.ts:95-179`: lockout (`failed_login_count`, `locked_until`) is counted and checked **only** inside the `signIn` Server Action.
  - `app.current_app_user_id()` and `app.touch_session()` never look at `locked_until`.
  - Supabase Auth `/auth/v1/token?grant_type=password` accepts attempts without a CAPTCHA token (probe: `400 invalid_credentials`, no CAPTCHA error).
- **Proof:** P9. A user with `locked_until` 30 min in the future still resolves as active and reads their own rows.
- **Why it matters:** F-ADM-13 (5 failures → lock) protects only PRET's own form.
- **Exploit:** the publishable key ships in the browser bundle. An attacker can try unlimited passwords against Supabase Auth directly, limited only by Supabase's per-IP rate limit, and PRET's counter never moves. Credential stuffing is the realistic case, and leaked-password protection is off (D27, D33). Once a password is found, the attacker signs in through PRET normally. Employee accounts (EMP/MGR) have no MFA by design. An account locked through the PRET form can still be used with a session obtained directly from Supabase.
- **Fix:**
  1. Enable Supabase Auth CAPTCHA (hCaptcha or Cloudflare Turnstile, available on the free plan) and pass the token from the login form. This was planned in ADR-0014.
  2. Treat `locked_until > now()` as inactive in `current_app_user_id()` (or in `touch_session`, ending the session).
  3. Tighten Supabase Auth rate limits for token grants.
  4. Optionally, ban the Auth user (`ban_duration`) for the lockout period.

**H2 — The web tier's database login can bypass RLS, alter tables and take over the audit role** · *Confirmed for `.env.local`; Vercel value not verifiable*
- **Where:**
  - `.env.local` `DATABASE_URL` logs in as **`postgres`**, which has `rolbypassrls = true` and owns all 100 `app` tables.
  - `postgres` is a member of `audit_owner`, `audit_writer`, `service_role`, `pret_app` and `pret_jobs`.
  - ADR-0002 designed `pret_app` (member of `authenticated` only) and `pret_jobs`, but both are **NOLOGIN**.
  - The only custom login roles are `postgres`, `authenticator` and `pgbouncer`, so Vercel must use one of them. Even `authenticator` can `SET ROLE service_role`.
- **Why it matters:** RLS holds only while every query runs inside `withUserTx`. The credential stored in Vercel (Hobby, one account owner) is effectively the database owner. With it, someone can:
  - `ALTER TABLE … DISABLE ROW LEVEL SECURITY`;
  - `SET ROLE audit_owner` and disable the append-only triggers to edit or delete audit rows, undetectably, because seals are not running (M2);
  - read every row. MyKad and bank numbers stay encrypted, but salary-adjacent, address, family-name, medical-attachment metadata and HR notes are plaintext.
- **Exploit:** a leaked Vercel env or log, a compromised Vercel account, or a future code path that reaches the pool outside `withUserTx` (only a lint rule prevents that).
- **Fix:**
  1. Give `pret_app` LOGIN with a strong password, `NOBYPASSRLS`, membership of `authenticated` only and no table ownership. Point `DATABASE_URL` (user pool) at it.
  2. Give `pret_jobs` (member of `service_role`) its own `JOBS_DATABASE_URL`.
  3. Keep `postgres` for migrations only, never in Vercel.
  4. Revoke `postgres`'s membership of `audit_owner` (grant it to a break-glass role used only with SA approval).

### Medium

**M1 — An Admin who is also an employee can read and change HR-only data on their own record** · *Confirmed (DB probes + code); UI click-through pending*
- **Where:**
  - RLS on `hr_notes`, `hr_note_revisions`, `employee_hr_private`, `employee_separation_details`, `probation_recommendations` and `employee_documents` is plain `is_admin()`, with no "not own" clause and no self-edit trigger.
  - Server Actions `createHrNote` / `updateHrNote` (`src/server/actions/employees.ts:874-888`) and `updateDocument` / `setDocumentActive` (:814-840) have no `isOwn` check. `createDocument` (:802) has one.
  - `src/server/queries/employees.ts:577` sets `addNote: true, viewActivity: true` on one's own record.
  - `audit.employee_trail` shows HR-note bodies for one's own record (P10).
- **Proof:** P1 (reads 1 note about self written by SA), P2 (inserts a note on self), P3 (updates own `employee_hr_private`), P10 (own trail shows note bodies).
- **Why it matters:**
  - PRD §16 gives EMP ✗ on HR notes and says "not own" applies to every role.
  - D29 says probation recommendations are not shown to the employee.
  - An employee-ADM can see notes, disciplinary letters, medical reports, exit and probation remarks about themselves, edit an HR note written about them, and hide or re-categorise their own disciplinary letter.
  - Revisions are kept, so edits stay traceable.
- **Fix:**
  - Add `employee_id IS DISTINCT FROM current_employee_id()` to the SELECT/INSERT/UPDATE policies of those six tables (SA included, consistent with FR-G-16).
  - Add `isOwn` checks to `createHrNote`, `updateHrNote`, `updateDocument`, `setDocumentActive` and `listHrNotes`.
  - Set `addNote` / `viewActivity` to `!isOwn`.
  - Filter one's own record out of `employee_trail`.
  - If Albert wants employee-Admins to see their own HR notes, record that as a decision.

**M2 — Audit tamper evidence and retention jobs are built but not scheduled** · *Confirmed*
- **Where:**
  - `audit.seal_day` and `audit.purge_expired` exist, but `cron.job` holds only the employee, leave and notification daily jobs.
  - `audit.daily_seals` has **0 rows**.
- **Why it matters:** ADR-0008's tamper evidence (the daily SHA-256 chain) is the only control against a privileged edit (see H2). Retention (PDPA s10) never runs.
- **Fix:**
  - Schedule `seal_day` nightly (sealing the previous MYT day) and check the chain in an SA screen or the daily job.
  - Schedule `purge_expired` and the file/export-expiry clean-up (D33).
  - Back-seal history before go-live.

**M3 — Security headers missing** · *Confirmed; known item*
- **Where:** `next.config.mjs` has no `headers()` and `vercel.json` has no `headers`. Live `/login` returns only HSTS and `x-powered-by: Next.js`.
- **Why it matters:** with no `X-Frame-Options` / `frame-ancestors`, approve, disburse and role-grant screens can be framed (clickjacking). There is no CSP backstop against XSS on pages showing personal data, and no `nosniff` on downloads. With no Referrer-Policy, deep links holding references (e.g. `/my/leave/LV-…`) can leak in the Referer header.
- **Fix:** add a `headers()` block:
  - `Content-Security-Policy` with `default-src 'self'`; `connect-src` to the Supabase project URL; `img-src 'self' data: blob:` plus the Supabase Storage host; `frame-ancestors 'none'`; nonce-based scripts for Next;
  - `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, and a `Permissions-Policy` limiting camera to the upload pages.
  - Also set `poweredByHeader: false`.

**M4 — Privileged controls relaxed on pret-dev** · *Confirmed; known (D32)*
- **State:** `security_settings.mfa_required_privileged = false`; idle timeouts 120 min (employee) / 60 min (privileged) against the spec's 30 / 15; lockout 10 min against the spec's 30.
- **Proof:** P12 / P12b. With MFA on, an aal1 ADM sees 1 `employee_personal` row (own); with MFA off, the same ADM sees all 15.
- **Also:** the QA login with ADM (SMP-01) has no MFA factor (`mfa_enrolled = false`).
- **Why it matters:** one phished Admin password exposes the whole employee master.
- **Fix:** see §7. Restore MFA, timeouts and lockout before real data, and remove the QA logins.

**M5 — No backups exist** · *Confirmed; known consequence of D27*
- Supabase Free has no restorable backups.
- The PRET nightly Storage copy and weekly DB dump (D20), declared mandatory before go-live in the 19/11 log, are not built. There is no job, route or script.
- **Why it matters:** PDPA s9 (security) and integrity. A bad migration or deletion would be unrecoverable.
- **Fix:** build and test-restore the backup (encrypted, Singapore, keys separate from data) before real data.

**M6 — PDPA operational features of R1.0 not built; no privacy notice published** · *Confirmed*
- F-ADM-16 (retention/anonymisation), F-ADM-17 (breach-readiness extract) and F-ADM-18 (DSR log) are R1.0 "Should" items, deferred since W2-002 and never scheduled. No tables or functions exist for them.
- `app.privacy_notices` has 0 rows.
- See §5. Albert must schedule them or accept them as manual processes for R1.0.

### Low

- **L1 — Any signed-in user's DB session can write arbitrary access-log entries** (*confirmed at DB level; not reachable from the app today*). `audit.write_access(...)` is executable by `authenticated` and checks only that the caller is active. P6 wrote a forged "reveal NRIC" row about another employee as an EMP, and P11 shows it appearing in that employee's Admin activity log. Rows are attributed to the real caller and all calls in `src/` pass fixed values, so this is defence in depth. **Fix:** revoke EXECUTE from `authenticated` and expose narrow wrappers (or check `p_action` / `p_entity_type` against a list and require admin for actions other than self-reveal).
- **L2 — Definer helpers disclose small facts for any id** (*confirmed at DB level; server-only*):
  - `app.employee_names(uuid[])` returns employee no. and **employment status** (e.g. notice period) for any id to any active user;
  - `app.user_name(uuid)`, `app.user_has_privileged_role(uuid)` and `app.active_delegate(uuid, …)` have no caller check (P7, P8).
  - **Fix:** restrict status to admins / team in `employee_names`; add `is_active_user()` plus a scope check to the others.
- **L3 — Password-reset link origin can come from request headers** (*suspected*). `appOrigin()` (`auth.ts:56-63`) falls back to `X-Forwarded-Host` / `Host` when `PRET_APP_URL` is unset, which it is on dev (W2-007 report). Supabase's redirect allow-list limits the damage, but its contents were not verified. **Fix:** set `PRET_APP_URL` in every environment, and keep the Auth "Redirect URLs" list exact (no wildcards).
- **L4 — Password rules live only in PRET** (*suspected*). The 12-character mixed rule (`policy.ts`) runs in Server Actions. A signed-in user can set a weaker password through Supabase Auth's `/auth/v1/user` with their own token, and the Auth minimum length was not verified. Leaked-password protection is unavailable (D27). **Fix:** set the Supabase Auth minimum length to 12 and require upper, lower, digit and symbol in the Auth settings.
- **L5 — 1-hour access token (D28)** (*accepted*). The impact is small because PRET checks status, roles and the idle timeout on every request and Storage reads re-check live. It matters in combination with H1 (no lock at request time). No change needed if H1 is fixed.
- **L6 — Security emails not delivered** (*known: N-52, D36*). Email is not configured, and the N-52 email never reaches the locked user. That means no N-50–N-53 or bank-change alerts by email, so employees would not learn of a lockout, role change or bank-detail change. **Fix:** configure Resend (planned `notify.interact.com.my`), fix N-52 before production, and test the security templates end to end.
- **L7 — Dependency advisories.** `next@15.5.29` pulls `postcss` ≤ 8.5.22 (GHSA-qx2v-qp2m-jg93 and others). This is build-time CSS processing of PRET's own code, so runtime risk is low. `exceljs` pulls `uuid` < 11.1.1 (buffer bounds, v3/v5/v6 only; not used that way). **Fix:** upgrade when Next ships a patched postcss; re-run `npm audit` in the release pipeline.
- **L8 — QA logins on pret-dev.** Three synthetic logins (SMP-04 employee, SMP-03 manager, SMP-01 + ADM without MFA), with credentials in git-ignored `private/qa-test-logins.txt`. Acceptable for dev. **Must be removed** (Auth users, `app_users`, role grant) before real data and never copied to production.

### Info

- **I1** — PRD §3 says ADM "cannot view audit/access logs", yet `audit.employee_trail` gives ADM a per-employee view that includes **access-log** rows (who revealed or exported). This is by design for F-EMP-21/28, but it conflicts with §3. Albert should confirm.
- **I2** — The Data API returns `503 PGRST002` rather than 404, and `pg_graphql` is not installed, so no data is reachable. Confirm in the dashboard (API settings) that the exposed-schemas list is empty or that the Data API is disabled, so a future schema-cache fix doesn't expose `public`.
- **I3** — Email and in-app summaries include the leave type (e.g. Hospitalisation), which allows inference about health. This is accepted under BR-NTF-02; reasons and diagnoses never appear (whitelisted placeholders plus the NRIC / long-number / sensitive-word guard, `email-templates.ts:211-230`).
- **I4** — A delegator can pick any active employee as delegate (BR-LV-60). While tasks are open, the delegate gains T1 view of the subject employees and their MC/receipt files (logged). This works as designed; it belongs in the user guide.
- **I5** — CSV exports neutralise formulas (`csv.ts`); XLSX is written as values by exceljs. The cron route requires a constant-time Bearer `CRON_SECRET` and fails closed (503) without it. Signed URLs last 60 s (bundle 300 s); grants are capped at 5 min by policy. **No issues.**

## 5. PDPA 2010 (as amended 2024) review

| Principle / duty | Status in R1.0 | Gap / action |
|---|---|---|
| **Notice and choice (s7)**: written notice in Malay and English | F-ADM-15 page is built; **no notice published** (0 rows). D14 puts the obligation on Interact, outside the system | Albert/Interact publishes the employee privacy notice (both languages) in PRET **before real data** |
| **Sensitive data (s40)**: health (MCs, OKU), religion | Collected with T4 isolation, logged HR reads and no manager access. D14 puts the lawful basis on the employer | Notice must state the health/religion purposes (leave and statutory). If relying on the employment-law exception, record it in Interact's PDPA file |
| **Disclosure (s8) / processor (s9(2))** | The outsourced Admin holds ADM, with an access window and expiry checked live, and every record they open is logged. D14: no DPA fields in the system | Keep a written processor contract with the outsourcing firm **outside the system** (security guarantees, confidentiality, return/deletion). Recommended before the external Admin gets real data |
| **Security (s9)** | Strong: forced RLS, encryption plus blind index, logged reveals and downloads, private buckets, MFA design, immutable audit, server-only access | H1, H2, M2, M3, M4, M5 must be closed |
| **Retention (s10)** | Settings exist (HR 7 y, payroll 7 y, audit 7 y, import files 30 d); `purge_expired` exists | Not scheduled (M2); F-ADM-16 anonymisation not built (M6). Accepting a manual process for R1.0 is possible *only* because no ex-employee data exists yet; schedule it before the first leaver passes the retention date |
| **Data integrity (s11)** | Self-update fields plus the change-request workflow with HR decision; audit before/after | — |
| **Access and correction (s12, s30–s35; 21 days)** | "My data" export built (W2-006; 7-day file, 3 a day); correction through CRs | F-ADM-18 DSR log not built. Until it is, SA keeps a manual register (request date, due date = +21 days, outcome) |
| **Portability (s43A, 2024)** | My-data export (machine-readable) partly meets it | — |
| **Breach notification (s12B, 2024): Commissioner ≤ 72 h; subjects without undue delay** | `audit.access_log` holds actor, employee ids, data categories, record counts and IP, so the raw material for an extract exists | F-ADM-17 extract not built; no incident register. Before real data: a written incident runbook (who decides, Commissioner form, 72 h clock) plus an SA SQL/CSV extract procedure from `access_log` |
| **DPO (s12A, 2024)** | Outside the system (D14) | Interact to check whether its thresholds require a DPO |
| **Cross-border transfer (s129, as amended)** | Supabase and Vercel in Singapore (R1) | Record the s129 basis (e.g. comparable protection, or necessity for the contract) in Interact's PDPA file |
| **Access logging** | Covered: reveals, T4 reads, file grants (trigger), exports, sensitive report rows, payment-list views, denied routes, external-admin record opens | L1 (forgeable rows) is defence in depth only |

## 6. Sign-off

**Decision: SHIP WITH CONDITIONS**, i.e. GATE 3 passed for R1.0 on the security lane, subject to these conditions:

1. **Before any real employee data is entered** (Kakitangan import or manual), or the production project is opened to staff:
   - fix **H1** and **H2** (or Albert formally accepts each, with reasons, in `01-decisions.md`);
   - fix **M1** (or record Albert's decision);
   - **M2:** schedule the seal and purge jobs;
   - **M3:** security headers;
   - **M4:** MFA, timeouts and lockout back to spec; QA logins removed;
   - **M5:** working backup with a tested restore;
   - the PDPA items marked "before real data" in §5.
2. **Before R1.0 production launch (1.0.0):** everything else in §7. The Low items can follow as tracked backlog work.

Severity count: **Critical 0 · High 2 · Medium 6 · Low 8 · Info 5.**

## 7. Pre-production checklist

| # | Item | Source | When |
|---|------|--------|------|
| 1 | Supabase Auth CAPTCHA on (Turnstile/hCaptcha) and wired into the login, reset and invite forms; Auth token-grant rate limits tightened | H1 | Before real data |
| 2 | `locked_until` enforced on every request (`current_app_user_id` / `touch_session`); lockout test added to a suite | H1 | Before real data |
| 3 | Dedicated LOGIN roles: `pret_app` (NOBYPASSRLS, member of `authenticated` only) for `DATABASE_URL`, and `pret_jobs` for `JOBS_DATABASE_URL`; `postgres` never in Vercel; `postgres` removed from `audit_owner` | H2 | Before real data |
| 4 | "Not own" on `hr_notes`, `hr_note_revisions`, `employee_hr_private`, `employee_separation_details`, `probation_recommendations`, `employee_documents`, plus own-record checks in the HR-note and document actions and own-record filtering of `employee_trail` (or Albert's decision recorded) | M1 | Before real data |
| 5 | `audit.seal_day` scheduled nightly, existing history sealed, chain verification visible to SA; `audit.purge_expired` and file/export expiry clean-up scheduled | M2 | Before real data |
| 6 | Security headers: CSP (incl. `frame-ancestors 'none'`), X-Frame-Options, X-Content-Type-Options, Referrer-Policy, Permissions-Policy; `poweredByHeader: false` | M3 (known) | Before real data |
| 7 | **MFA required for ADM/SA switched back on** (`mfa_required_privileged = true`, D19/D32); every ADM/SA (incl. the external Admin) enrolled | M4, D32 | Before real data |
| 8 | Idle timeouts back to **15 min ADM/SA, 30 min others**; lockout **5 failures / 30 min** | M4, D32 | Before real data |
| 9 | QA test logins removed from pret-dev (Auth users, `app_users`, ADM grant); `private/qa-test-logins.txt` deleted; never recreated in production | L8 | Before real data |
| 10 | PRET's own backup (nightly encrypted Storage copy and weekly DB dump, Singapore) built, **restore tested**, keys stored apart from the data | M5, D20/D27 | Before real data |
| 11 | Field-encryption keys: production `PRET_FIELD_KEY_V1` (and a dedicated `PRET_BLIND_INDEX_KEY`) generated fresh for production, never reused from dev; Albert's offline escrow copy verified by a test decrypt | D19, ADR-0003 | Before real data |
| 12 | Employee privacy notice (Malay and English) published in PRET (F-ADM-15); purposes include health/religion; s129 transfer basis recorded | §5 | Before real data |
| 13 | Written processor contract with the outsourced Admin's firm (outside the system) | §5 | Before the external Admin sees real data |
| 14 | Breach runbook (72 h Commissioner clock, extract procedure from `audit.access_log`) and a manual DSR register until F-ADM-17/18 exist; F-ADM-16/17/18 scheduled in the backlog | M6, §5 | Before real data (runbook); backlog item |
| 15 | **Leaked-password protection:** unavailable on the free tier (D27/D33). Accepted, compensated by CAPTCHA (#1), the 12-char rule also set in Supabase Auth settings (#16) and MFA for privileged roles (#7). Revisit if a paid plan is ever adopted | D27, L4 | Accepted; recorded |
| 16 | Supabase Auth settings: minimum password length 12 with required character classes; reset link 1 h; refresh-token rotation and reuse detection on; sign-ups stay disabled; redirect allow-list exact | L3, L4, ADR-0014 | Before launch |
| 17 | **Access token 1 h (D28):** accepted; live checks cover it once #2 is done. No change | D28, L5 | Accepted |
| 18 | `PRET_APP_URL`, `CRON_SECRET` (long random, per environment) and `SUPABASE_SECRET_KEY` set in Vercel production, server-only (no `NEXT_PUBLIC_` prefix) | L3, cron | Before launch |
| 19 | Email configured (Resend, `notify.interact.com.my` with SPF/DKIM/DMARC; `PRET_EMAIL_DELIVERY=live` only in production); **N-52 fixed** so the locked user is told; N-50–N-53 and bank-change alerts tested | L6, D36, N-52 | Before launch |
| 20 | Data API off / no exposed schemas confirmed in the production dashboard; `get_advisors` (security + performance) run on production with zero un-registered findings | I2, rls §10 | Before launch |
| 21 | Browser click-through per role (EMP, MGR, ADM, SA; 1280 px and 360 px) incl. M1 screens, document download logging, Storage upload to another employee's path refused, idle sign-out | §2 not verified | Before launch |
| 22 | `npm audit` clean or advisories triaged; Next upgraded when a patched postcss is available | L7 | Before launch |
| 23 | Narrow `audit.write_access` and the id-taking helper definers (`employee_names` status, `user_name`, `user_has_privileged_role`, `active_delegate`) | L1, L2 | Backlog (before R1.1) |
| 24 | Second Super Admin named and enrolled with MFA (D22), so SA actions such as payroll approval and audit review do not depend on one person | D22 | Before R1.1 |
