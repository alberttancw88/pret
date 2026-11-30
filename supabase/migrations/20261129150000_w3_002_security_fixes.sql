-- PRET W3-002 · 01 — GATE 3 fix round, database part (security review H1, M1/D37a, D37b, M2, L1, L2; QA-D-01).
-- No personal data is read or written by this migration (the QA-D-01 backfill is a separate, keyed server-side script).

-- ===========================================================================
-- H1 — a locked account is not signed in, on every request and in every RLS helper.
-- current_app_user_id() is the root of every helper (is_active_user, has_role, is_admin, current_employee_id …),
-- so a session obtained directly from Supabase Auth while PRET has the account locked sees nothing.
-- ===========================================================================
create or replace function app.current_app_user_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select u.id
    from app.app_users u
   where u.auth_user_id = auth.uid()
     and u.status = 'active'
     and (u.locked_until is null or u.locked_until <= now())
     and u.access_start_date <= app.today_myt()
     and (u.access_end_date is null or u.access_end_date >= app.today_myt())
$$;

alter table app.app_sessions drop constraint app_sessions_end_reason_check;
alter table app.app_sessions add constraint app_sessions_end_reason_check
  check (end_reason in ('logout','idle_timeout','disabled','expired','role_change','password_reset','mfa_reset','password_change','locked'));

-- The session of a locked account ends (status 'locked'), so it does not resume when the lock expires.
create or replace function app.touch_session(p_ip inet default null, p_user_agent text default null)
returns table (status text, idle_timeout_min int)
language plpgsql security definer set search_path = '' as $$
declare
  v_user    uuid := app.current_app_user_id();
  v_sid     uuid;
  v_aal     text := app.current_aal();
  v_priv    boolean;
  v_timeout int;
  s         app.app_sessions%rowtype;
begin
  begin
    v_sid := nullif(auth.jwt() ->> 'session_id', '')::uuid;
  exception when others then v_sid := null;
  end;
  if v_user is null then
    if exists (select 1 from app.app_users u where u.auth_user_id = auth.uid() and u.locked_until > now()) then
      if v_sid is not null then
        update app.app_sessions a set ended_at = now(), end_reason = 'locked' where a.session_id = v_sid and a.ended_at is null;
      end if;
      return query select 'locked'::text, 0; return;
    end if;
    return query select 'inactive'::text, 0; return;
  end if;
  if v_sid is null then
    return query select 'no_session'::text, 0; return;
  end if;

  v_priv := exists (select 1 from app.user_roles r where r.user_id = v_user and r.revoked_at is null);
  select case when v_priv then st.idle_timeout_min_privileged else st.idle_timeout_min_employee end
    into v_timeout from app.security_settings st where st.id = 1;
  v_timeout := coalesce(v_timeout, case when v_priv then 15 else 30 end);

  select * into s from app.app_sessions a where a.session_id = v_sid for update;
  if not found then
    insert into app.app_sessions (session_id, user_id, aal, ip, user_agent)
    values (v_sid, v_user, v_aal, p_ip, left(p_user_agent, 500));
    return query select 'ok'::text, v_timeout; return;
  end if;
  if s.user_id <> v_user then
    raise exception 'PRET-AUTH-SESSION' using errcode = '42501';
  end if;
  if s.ended_at is not null then
    return query select 'ended'::text, v_timeout; return;
  end if;
  if s.last_seen_at < now() - make_interval(mins => v_timeout) then
    update app.app_sessions a set ended_at = now(), end_reason = 'idle_timeout' where a.session_id = v_sid;
    return query select 'idle_timeout'::text, v_timeout; return;
  end if;
  if s.last_seen_at < now() - interval '30 seconds' or s.aal is distinct from v_aal then
    update app.app_sessions a
       set last_seen_at = now(), aal = v_aal,
           ip = coalesce(p_ip, a.ip), user_agent = coalesce(left(p_user_agent, 500), a.user_agent)
     where a.session_id = v_sid;
  end if;
  return query select 'ok'::text, v_timeout;
end $$;

-- ===========================================================================
-- L2 helper: "system context" = a scheduled job (pg_cron as postgres, role GUC 'none') or withJobTx
-- (SET ROLE service_role). The role GUC keeps the caller's SET ROLE inside SECURITY DEFINER functions, so an
-- interactive request (SET ROLE authenticated) is never system. Executable only by its owner (definers call it).
-- ===========================================================================
create or replace function app.is_system_ctx() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(nullif(current_setting('role', true), ''), 'none') in ('none', 'service_role')
$$;
revoke execute on function app.is_system_ctx() from public, anon, authenticated, service_role;

-- ===========================================================================
-- QA-D-01 — the SOCSO number is never a plaintext copy of the MyKad.
-- * NULL socso_no = "same as MyKad" (resolved from the encrypted MyKad by the server when needed); it is not "missing".
-- * A 12-digit SOCSO number ending in the employee's MyKad last 4 is refused (the server also compares blind indexes).
-- * The audit trigger never copies a MyKad-shaped value into audit.audit_log.
-- ===========================================================================
create or replace function app.tg_statutory_socso_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_digits text; v_last4 text;
begin
  if new.socso_no is null or (tg_op = 'UPDATE' and new.socso_no is not distinct from old.socso_no) then
    return new;
  end if;
  v_digits := upper(regexp_replace(new.socso_no, '[\s-]', '', 'g'));
  if v_digits ~ '^[0-9]{12}$' then
    select p.nric_last4 into v_last4 from app.employee_personal p where p.employee_id = new.employee_id;
    if v_last4 is null or right(v_digits, 4) = v_last4 then
      raise exception 'PRET-STAT-SOCSO-MYKAD: leave the SOCSO number blank when it is the MyKad number' using errcode = '23514';
    end if;
  end if;
  return new;
end $$;
revoke execute on function app.tg_statutory_socso_guard() from public, anon, authenticated, service_role;
create trigger tg_05_socso_guard before insert or update on app.employee_statutory_profiles
  for each row execute function app.tg_statutory_socso_guard();

-- Completeness (F-EMP-29 / S-RP-09): a blank SOCSO number is complete when the MyKad is on file ("same as MyKad").
create or replace function app.employee_completeness(p_ids uuid[])
returns table (employee_id uuid, missing text[], missing_payroll text[], total_checks int)
language sql stable security definer set search_path = '' as $$
  select e.id,
    array_remove(array[
      case when p.employee_id is null then 'personal' end,
      case when not exists (select 1 from app.employee_emergency_contacts c where c.employee_id = e.id) then 'emergency_contact' end,
      case when ms.marital_status is null then 'marital_status' end,
      case when ms.marital_status = 'married' and not exists (select 1 from app.employee_spouses s
              where s.employee_id = e.id and s.record_status = 'current') then 'spouse' end,
      case when e.manager_employee_id is null and not coalesce(h.is_top_of_org, false) then 'manager' end,
      case when b.id is null then 'payment_method' end
    ], null),
    array_remove(array[
      case when coalesce(sp.pay_pcb, true) and sp.income_tax_no is null then 'income_tax_no' end,
      case when coalesce(sp.pay_epf, true) and sp.epf_no is null then 'epf_no' end,
      case when coalesce(sp.pay_socso, true) and sp.socso_no is null and p.nric_enc is null then 'socso_no' end,
      case when coalesce(sp.pay_socso, true) and sp.socso_category is null then 'socso_category' end,
      case when coalesce(b.payment_method, 'bank_transfer') = 'bank_transfer' and b.account_no_last4 is null then 'bank_account' end,
      case when exists (select 1 from app.employee_spouses s where s.employee_id = e.id and s.record_status = 'current'
              and s.working_status = 'not_working' and s.relief_claimed_by_employee is null) then 'spouse_relief' end,
      case when exists (select 1 from app.employee_children c where c.employee_id = e.id and c.is_active
              and (c.pcb_category is null or c.relief_share is null)) then 'child_pcb' end
    ], null),
    13
    from app.employees e
    left join app.employee_personal p on p.employee_id = e.id
    left join app.employee_hr_private h on h.employee_id = e.id
    left join app.employee_statutory_profiles sp on sp.employee_id = e.id
    left join lateral (select m.marital_status from app.employee_marital_history m
                        where m.employee_id = e.id and m.effective_date <= app.today_myt()
                        order by m.effective_date desc limit 1) ms on true
    left join lateral (select x.id, x.payment_method, x.account_no_last4 from app.employee_bank_accounts x
                        where x.employee_id = e.id and x.effective_from <= app.today_myt()
                        order by x.effective_from desc limit 1) b on true
   where e.id = any(p_ids) and app.is_admin()
$$;

-- ===========================================================================
-- M1 / D37a — "not own record" on the HR-only tables (FR-G-16; SA included): an Admin cannot see or change HR notes,
-- HR-private fields, separation details, probation recommendations or HR documents about themselves.
-- The employee's own branches (visible documents, own probation recommendations as recommender) are unchanged.
-- ===========================================================================
alter policy hr_notes_select on app.hr_notes
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy hr_notes_insert on app.hr_notes
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy hr_notes_update on app.hr_notes
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy note_revisions_select on app.hr_note_revisions
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));

alter policy hr_private_select on app.employee_hr_private
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy hr_private_insert on app.employee_hr_private
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy hr_private_update on app.employee_hr_private
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));

alter policy separation_details_select on app.employee_separation_details
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy separation_details_insert on app.employee_separation_details
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy separation_details_update on app.employee_separation_details
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));

alter policy probation_rec_select on app.probation_recommendations
  using (((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
         or recommended_by = (select app.current_app_user_id()));
alter policy probation_rec_insert on app.probation_recommendations
  with check (recommended_by = (select app.current_app_user_id())
              and (app.is_manager_of(employee_id)
                   or ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))));

alter policy documents_select on app.employee_documents
  using (((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
         or (app.is_self(employee_id) and visible_to_employee and is_active));
alter policy documents_insert on app.employee_documents
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));
alter policy documents_update on app.employee_documents
  using ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()))
  with check ((select app.is_admin()) and employee_id is distinct from (select app.current_employee_id()));

-- Files behind one's own HR documents: not through the Admin branch (the employee branch still serves visible ones).
alter policy files_select on app.files
  using (app.can_read_file(id)
         or ((select app.is_admin()) and not (subject = 'employee_document' and app.is_self(owner_employee_id)))
         or (status = 'pending_upload' and created_by = (select app.current_app_user_id())));

create or replace function app.can_read_file(p_file_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from app.files f
     where f.id = p_file_id and f.status = 'active'
       and (   (f.subject in ('employee_photo','privacy_notice','company_asset') and app.is_active_user())
            or (app.is_admin() and not (f.subject = 'generated_output' and app.is_my_data_export_file(f.id))
                and not (f.subject = 'employee_document' and app.is_self(f.owner_employee_id)))
            or (app.is_self(f.owner_employee_id) and f.subject in ('leave_attachment','claim_receipt','tp1_doc'))
            or (f.subject = 'leave_attachment'
                and (exists (select 1 from app.leave_application_files lf join app.approval_tasks t on t.leave_application_id = lf.application_id
                              where lf.file_id = f.id and t.status = 'open' and app.can_act_on_task(t.id))
                     or exists (select 1 from app.replacement_credits c join app.approval_tasks t on t.replacement_credit_id = c.id
                                 where c.attachment_file_id = f.id and t.status = 'open' and app.can_act_on_task(t.id))))
            or (f.subject = 'claim_receipt'
                and exists (select 1 from app.claim_line_files lf join app.claim_lines l on l.id = lf.claim_line_id join app.claims c on c.id = l.claim_id
                             where lf.file_id = f.id and c.status <> 'new'
                               and (app.is_manager_of(c.employee_id)
                                    or exists (select 1 from app.approval_tasks t where t.claim_id = c.id and t.status = 'open' and app.can_act_on_task(t.id)))))
            or (f.subject = 'employee_document' and app.is_self(f.owner_employee_id)
                and exists (select 1 from app.employee_documents d
                             where d.file_id = f.id and d.employee_id = f.owner_employee_id and d.is_active and d.visible_to_employee
                               and d.category not in ('mykad_copy','medical_report','disciplinary_letter','bank_proof')))
            or (f.subject = 'change_request_doc' and app.is_self(f.owner_employee_id)
                and not exists (select 1 from app.change_request_files cf join app.change_requests c on c.id = cf.change_request_id
                                 where cf.file_id = f.id and c.status <> 'submitted'))
            or (f.subject = 'generated_output' and app.is_self(f.owner_employee_id)
                and f.created_by = app.current_app_user_id()
                and (not app.is_my_data_export_file(f.id)
                     or exists (select 1 from app.export_jobs j join app.export_files x on x.id = j.result_export_file_id
                                 where x.file_id = f.id and j.requested_by = app.current_app_user_id()
                                   and j.status = 'succeeded' and j.expires_at > now())))))
$$;

-- ===========================================================================
-- L2 — caller checks on id-taking definer helpers.
-- ===========================================================================
-- Employment status (e.g. notice period) only for people the caller may see (self / team / open task / ADM-SA).
create or replace function app.employee_names(p_ids uuid[])
returns table (id uuid, employee_no text, full_name text, preferred_name text, status app.employment_status)
language sql stable security definer set search_path = '' as $$
  select e.id, e.employee_no, e.full_name, e.preferred_name,
         case when app.can_see_team_row(e.id) then e.status end
    from app.employees e
   where e.id = any(p_ids) and coalesce(cardinality(p_ids), 0) <= 2000 and app.is_active_user()
$$;

-- Names: signed-in active users (directory-level information) and system jobs only.
create or replace function app.user_name(p_user_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case when app.is_active_user() or app.is_system_ctx() then
    coalesce((select coalesce(e.preferred_name, e.full_name) from app.app_users u join app.employees e on e.id = u.employee_id where u.id = p_user_id),
             (select u.display_name from app.app_users u where u.id = p_user_id))
  end
$$;

-- Whether someone holds ADM/SA: only for ADM/SA, the user themself and system jobs (null otherwise).
create or replace function app.user_has_privileged_role(p_user_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select case when app.is_system_ctx() or app.is_admin() or p_user_id = app.current_app_user_id() then
    exists (select 1 from app.user_roles r where r.user_id = p_user_id and r.revoked_at is null)
  end
$$;

-- Delegations: active users and system jobs only. (No narrower scope: the approval engine resolves an approver's
-- delegate inside the submitting employee's transaction, BR-LV-60.)
create or replace function app.active_delegate(p_user_id uuid, p_on date, p_scope text) returns uuid
language sql stable security definer set search_path = '' as $$
  select d.delegate_user_id from app.delegations d
   where d.delegator_user_id = p_user_id and d.cancelled_at is null and p_on between d.valid_from and d.valid_to
     and (d.scope::text = p_scope or d.scope = 'both')
     and (app.is_active_user() or app.is_system_ctx())
   order by d.created_at desc limit 1
$$;

-- ===========================================================================
-- Audit-schema changes (owner audit_writer replaces its own functions, as in W2-003 · 07).
-- ===========================================================================
grant execute on function app.is_sa(), app.is_self(uuid), app.can_see_team_row(uuid), app.is_system_ctx() to audit_writer;
grant create on schema audit to audit_writer;          -- needed only while the owner creates / replaces the functions
set role audit_writer;

-- QA-D-01: MyKad-shaped strings (YYMMDD-PB-###G, with or without hyphens) never reach audit_log.changes.
create or replace function audit.redact_mykad(p_value jsonb) returns jsonb
language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value) = 'string' and (p_value #>> '{}') ~ '^\s*[0-9]{6}-?[0-9]{2}-?[0-9]{4}\s*$'
              then to_jsonb('[redacted: MyKad]'::text) else p_value end
$$;

create or replace function audit.tg_log_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_old jsonb := case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end;
  v_new jsonb := case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end;
  v_row jsonb;
  v_changes jsonb := '{}'::jsonb;
  v_ignore text[] := array['updated_at','updated_by','version','created_at','created_by','last_login_at','failed_login_count'];
  v_redact text[] := array['token_hash'];
  v_key text;
  v_action app.audit_action;
  v_actor uuid := app.current_app_user_id();
  v_cats app.data_category[] := '{}';
  v_ref text;
  v_emp text;
  v_id text;
begin
  v_row := coalesce(v_new, v_old);
  for v_key in select jsonb_object_keys(v_row) loop
    continue when v_key = any(v_ignore);
    if tg_op = 'UPDATE' and (v_old -> v_key) is not distinct from (v_new -> v_key) then continue; end if;
    if tg_op = 'INSERT' and jsonb_typeof(v_new -> v_key) = 'null' then continue; end if;
    if tg_op = 'DELETE' and jsonb_typeof(v_old -> v_key) = 'null' then continue; end if;
    v_changes := v_changes || jsonb_build_object(v_key,
                   case when v_key = any(v_redact) then to_jsonb(array['[redacted]'])
                        else jsonb_build_array(audit.redact_mykad(v_old -> v_key), audit.redact_mykad(v_new -> v_key)) end);
  end loop;
  if tg_op = 'UPDATE' and v_changes = '{}'::jsonb then
    return null;
  end if;

  v_action := case tg_op
                when 'INSERT' then 'create'
                when 'DELETE' then 'delete_draft'
                else case when v_old ? 'status' and (v_old -> 'status') is distinct from (v_new -> 'status')
                          then 'status_change' else 'update' end
              end::app.audit_action;
  if tg_nargs > 0 and coalesce(tg_argv[0], '') <> '' then
    v_cats := string_to_array(tg_argv[0], ',')::app.data_category[];
  end if;
  if tg_nargs > 1 and coalesce(tg_argv[1], '') <> '' then
    v_ref := v_row ->> tg_argv[1];
  end if;
  v_id  := v_row ->> 'id';
  v_emp := coalesce(v_row ->> 'employee_id', v_row ->> 'owner_employee_id');

  insert into audit.audit_log (actor_user_id, actor_user_type, actor_roles, actor_label, on_behalf_employee_id,
                               action, entity_type, entity_id, entity_ref, employee_id, changes, reason,
                               ip, user_agent, request_id, data_categories)
  values (v_actor,
          case when v_actor is not null then app.current_user_type() end,
          case when v_actor is not null then app.current_role_codes() else '{}'::text[] end,
          coalesce(audit.ctx_text('app.actor_label'), case when v_actor is null then 'system' end),
          audit.ctx_uuid('app.on_behalf_employee_id'),
          v_action, tg_table_name,
          case when v_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then v_id::uuid end,
          v_ref,
          case when v_emp ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then v_emp::uuid end,
          v_changes,
          audit.ctx_text('app.reason'),
          audit.ctx_inet('app.client_ip'), left(audit.ctx_text('app.user_agent'), 500), audit.ctx_uuid('app.request_id'),
          v_cats);
  return null;
end $$;

-- L1: the session-facing access-log writer. Actions are limited to the server's AccessEvent list; a non-Admin may only
-- log events about people they can see (self / team / open task), and may reveal only their own values. Database
-- definers (owned by postgres) keep calling audit.write_access directly; `authenticated` no longer can.
create or replace function audit.log_access(p_action app.audit_action, p_entity_type text, p_entity_id uuid,
                                            p_employee_ids uuid[], p_fields text[], p_categories app.data_category[],
                                            p_reason text default null, p_entity_ref text default null,
                                            p_record_count int default null, p_file_id uuid default null,
                                            p_export_file_id uuid default null)
returns bigint
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_ids uuid[] := coalesce(array_remove(p_employee_ids, null), '{}');
  v_id uuid;
begin
  if app.current_app_user_id() is null then
    raise exception 'PRET-ACC-401' using errcode = '42501';
  end if;
  if p_action::text <> all (array['view_sensitive','reveal','download','export','import','record_open']) then
    raise exception 'PRET-ACC-403: this action cannot be logged here' using errcode = '42501';
  end if;
  if char_length(coalesce(p_entity_type, '')) not between 1 and 80 or cardinality(v_ids) > 5000 then
    raise exception 'PRET-ACC-403: invalid access-log entry' using errcode = '42501';
  end if;
  if not app.is_admin() then
    if p_action::text in ('import', 'download') then
      raise exception 'PRET-ACC-403: this action cannot be logged here' using errcode = '42501';
    end if;
    foreach v_id in array v_ids loop
      if (p_action = 'reveal' and not app.is_self(v_id)) or not app.can_see_team_row(v_id) then
        raise exception 'PRET-ACC-403: not your record' using errcode = '42501';
      end if;
    end loop;
  end if;
  return audit.write_access(p_action, p_entity_type, p_entity_id, v_ids, p_fields, p_categories, p_reason, p_entity_ref,
                            p_record_count, p_file_id, p_export_file_id);
end $$;

-- D37b + M1: the per-employee activity trail. Never one's own record (another Admin/SA handles it); access-log rows
-- (who revealed / exported) only for the Super Admin.
create or replace function audit.employee_trail(p_employee_id uuid, p_from date, p_to date)
returns table (source text, id bigint, occurred_at timestamptz, actor_user_id uuid, actor_label text, action app.audit_action,
               entity_type text, entity_id uuid, entity_ref text, changes jsonb, reason text, on_behalf boolean,
               data_categories app.data_category[], fields text[], record_count int)
language sql stable security definer set search_path = '' as $$
  select * from (
    select 'audit'::text, a.id, a.occurred_at, a.actor_user_id, a.actor_label, a.action, a.entity_type, a.entity_id, a.entity_ref,
           (select jsonb_object_agg(j.k, case
                     when j.k ~ '(_enc|_bidx)$' then '["[encrypted]","[encrypted]"]'::jsonb
                     when j.k in ('religion','is_oku','oku_card_no') then '["[sensitive]","[sensitive]"]'::jsonb
                     when a.entity_type = 'change_request_items' and j.k in ('new_value','current_display') then '["[masked]","[masked]"]'::jsonb
                     else j.v end)
              from jsonb_each(coalesce(a.changes, '{}'::jsonb)) as j(k, v)),
           a.reason, a.on_behalf_employee_id is not null, a.data_categories, '{}'::text[], null::int
      from audit.audit_log a
     where (a.employee_id = p_employee_id or (a.entity_type = 'employees' and a.entity_id = p_employee_id))
       and a.occurred_at >= coalesce(p_from, date '2000-01-01')::timestamp at time zone 'Asia/Kuala_Lumpur'
       and a.occurred_at <  (coalesce(p_to, date '2999-12-31') + 1)::timestamp at time zone 'Asia/Kuala_Lumpur'
    union all
    select 'access'::text, x.id, x.occurred_at, x.actor_user_id, null, x.action, x.entity_type, x.entity_id, x.entity_ref,
           null::jsonb, x.reason, false, x.data_categories, x.fields, x.record_count
      from audit.access_log x
     where p_employee_id = any(x.employee_ids)
       and app.is_sa()
       and x.occurred_at >= coalesce(p_from, date '2000-01-01')::timestamp at time zone 'Asia/Kuala_Lumpur'
       and x.occurred_at <  (coalesce(p_to, date '2999-12-31') + 1)::timestamp at time zone 'Asia/Kuala_Lumpur'
  ) t
  where app.is_admin() and p_employee_id is distinct from app.current_employee_id()
  order by t.occurred_at desc, t.id desc
  limit 5000
$$;

-- M2: seal every complete MYT day not sealed yet (back-seals history; idempotent), oldest first so the chain holds.
create or replace function audit.seal_through(p_to date) returns int
language plpgsql volatile security definer set search_path = '' as $$
declare v_from date; v_d date; v_n int := 0;
begin
  if p_to >= (now() at time zone 'Asia/Kuala_Lumpur')::date then
    raise exception 'PRET-AUDIT-SEAL: only completed days can be sealed' using errcode = '22023';
  end if;
  select least((select max(s.seal_date) from audit.daily_seals s where s.table_name = 'audit_log'),
               (select max(s.seal_date) from audit.daily_seals s where s.table_name = 'access_log')) + 1
    into v_from;
  if v_from is null then
    select least((select min((a.occurred_at at time zone 'Asia/Kuala_Lumpur')::date) from audit.audit_log a),
                 (select min((x.occurred_at at time zone 'Asia/Kuala_Lumpur')::date) from audit.access_log x))
      into v_from;
  end if;
  if v_from is null then return 0; end if;
  v_d := v_from;
  while v_d <= p_to and v_n < 4000 loop
    perform audit.seal_day(v_d);
    v_n := v_n + 1;
    v_d := v_d + 1;
  end loop;
  return v_n;
end $$;

-- M2: chain verification for the Super Admin (and the nightly job): recomputes every sealed day's digest.
create or replace function audit.seal_status()
returns table (table_name text, first_sealed date, sealed_through date, days_sealed int, broken_days date[])
language plpgsql stable security definer set search_path = '' as $$
declare
  t text; s record; v_prev bytea; v_body text; v_digest bytea; v_broken date[]; v_first date; v_last date; v_n int;
begin
  if not (app.is_sa() or app.is_system_ctx()) then
    raise exception 'PRET-ACC-403' using errcode = '42501';
  end if;
  foreach t in array array['audit_log', 'access_log'] loop
    v_prev := null; v_broken := '{}'; v_first := null; v_last := null; v_n := 0;
    for s in select * from audit.daily_seals d where d.table_name = t order by d.seal_date loop
      if t = 'audit_log' then
        select coalesce(string_agg(row_to_json(a)::text, E'\n' order by a.id), '') into v_body from audit.audit_log a
         where a.occurred_at >= (s.seal_date::timestamp at time zone 'Asia/Kuala_Lumpur')
           and a.occurred_at <  ((s.seal_date + 1)::timestamp at time zone 'Asia/Kuala_Lumpur');
      else
        select coalesce(string_agg(row_to_json(a)::text, E'\n' order by a.id), '') into v_body from audit.access_log a
         where a.occurred_at >= (s.seal_date::timestamp at time zone 'Asia/Kuala_Lumpur')
           and a.occurred_at <  ((s.seal_date + 1)::timestamp at time zone 'Asia/Kuala_Lumpur');
      end if;
      v_digest := extensions.digest(coalesce(s.prev_digest, ''::bytea) || convert_to(v_body, 'UTF8'), 'sha256');
      if v_digest is distinct from s.digest or s.prev_digest is distinct from v_prev then
        v_broken := v_broken || s.seal_date;
      end if;
      v_prev := s.digest; v_first := coalesce(v_first, s.seal_date); v_last := s.seal_date; v_n := v_n + 1;
    end loop;
    table_name := t; first_sealed := v_first; sealed_through := v_last; days_sealed := v_n; broken_days := v_broken;
    return next;
  end loop;
end $$;

-- privileges are set by the owner (grants made by audit_writer)
revoke execute on function audit.redact_mykad(jsonb) from public, anon, authenticated, service_role;
revoke execute on function audit.log_access(app.audit_action, text, uuid, uuid[], text[], app.data_category[], text, text, int, uuid, uuid)
  from public, anon, authenticated, service_role;
grant execute on function audit.log_access(app.audit_action, text, uuid, uuid[], text[], app.data_category[], text, text, int, uuid, uuid)
  to authenticated;
-- L1: sessions log through audit.log_access only
revoke execute on function audit.write_access(app.audit_action, text, uuid, uuid[], text[], app.data_category[], text, text, int, uuid, uuid)
  from authenticated;
revoke execute on function audit.seal_through(date), audit.seal_status() from public, anon, authenticated, service_role;
grant execute on function audit.seal_through(date) to service_role;
grant execute on function audit.seal_status() to authenticated, service_role;
reset role;
revoke create on schema audit from audit_writer;

-- ===========================================================================
-- M2 — retention clean-up of short-lived database rows (the Storage files themselves are purged by the daily Vercel
-- job through the Storage API, src/server/jobs/retention.ts — Supabase forbids deleting storage.objects in SQL).
-- ===========================================================================
create or replace function app.run_retention_daily_job() returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare v_grants int; v_rl int;
begin
  perform set_config('app.actor_label', 'system:retention-daily', true);
  delete from app.file_access_grants g where g.expires_at < now() - interval '1 day';      -- each grant is in access_log
  get diagnostics v_grants = row_count;
  delete from private.rate_limit_counters r where r.window_start < now() - interval '1 day';
  get diagnostics v_rl = row_count;
  return jsonb_build_object('file_access_grants', v_grants, 'rate_limit_counters', v_rl);
end $$;
revoke execute on function app.run_retention_daily_job() from public, anon, authenticated, service_role;
grant execute on function app.run_retention_daily_job() to service_role;

-- Back-seal everything up to yesterday (MYT), then schedule (pg_cron, UTC):
--   00:40 MYT nightly seal of the previous day · 00:45 MYT retention clean-up · Sundays 00:50 MYT audit retention purge (7 years)
select audit.seal_through((now() at time zone 'Asia/Kuala_Lumpur')::date - 1);
select cron.schedule('pret-audit-seal', '40 16 * * *', $cron$select audit.seal_through((now() at time zone 'Asia/Kuala_Lumpur')::date - 1)$cron$);
select cron.schedule('pret-retention-daily', '45 16 * * *', $cron$select app.run_retention_daily_job()$cron$);
select cron.schedule('pret-audit-purge', '50 16 * * 0', $cron$select audit.purge_expired(7)$cron$);
