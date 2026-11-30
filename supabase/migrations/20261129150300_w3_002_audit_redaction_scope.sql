-- PRET W3-002 · 04 — QA-D-01 follow-up: the MyKad redaction in audit.tg_log_change no longer applies to company records
-- (company_statutory / company_profile), whose 12-digit SSM registration number has the same shape as a MyKad.
grant create on schema audit to audit_writer;          -- needed only while the owner replaces the function
set role audit_writer;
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
                        -- company identifiers (e.g. the 12-digit SSM number) are not personal data: kept as they are
                        when tg_table_name in ('company_statutory', 'company_profile') then jsonb_build_array(v_old -> v_key, v_new -> v_key)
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
reset role;
revoke create on schema audit from audit_writer;
