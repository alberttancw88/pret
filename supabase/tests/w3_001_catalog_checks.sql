-- PRET W3-001 (GATE 3 QA) — schema-wide, READ-ONLY catalog checks. No fixtures, no data changes.
-- Complements the per-wave suites (which each check only their own tables). Everything runs inside one transaction rolled back.
--   DATABASE_CA_CERT_FILE=private/supabase-ca.crt node --env-file=.env.local supabase/tests/run.cjs supabase/tests/w3_001_catalog_checks.sql
begin;
create temp table t_results (id serial primary key, test text not null, pass boolean not null, detail text);
create function pg_temp.r(p_test text, p_pass boolean, p_detail text default null) returns void
language sql as $$ insert into t_results (test, pass, detail) values (p_test, coalesce(p_pass, false), left(p_detail, 600)) $$;

do $$
declare v text; n int;
begin
  -- S1 every table in app + public has RLS enabled AND forced
  select string_agg(c.relname, ', ') into v from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname in ('app','public') and c.relkind in ('r','p') and not (c.relrowsecurity and c.relforcerowsecurity);
  perform pg_temp.r('S1 RLS enabled and forced on every table in app and public', v is null, v);

  -- S2 every table has at least one policy (no default-deny-only tables that were meant to be readable are flagged as info, not failure)
  select string_agg(c.relname, ', ') into v from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'app' and c.relkind in ('r','p') and not exists (select 1 from pg_policy p where p.polrelid = c.oid);
  perform pg_temp.r('S2 tables with no policy at all (deny-all; informational list)', true, coalesce(v, 'none'));

  -- S3 no FOR ALL policies, none granted to PUBLIC/anon
  select count(*) into n from pg_policy p join pg_class c on c.oid = p.polrelid join pg_namespace s on s.oid = c.relnamespace
   where s.nspname in ('app','public') and p.polcmd = '*';
  perform pg_temp.r('S3 no FOR ALL policies anywhere', n = 0, n::text);
  select count(*) into n from pg_policy p join pg_class c on c.oid = p.polrelid join pg_namespace s on s.oid = c.relnamespace
   where s.nspname in ('app','public') and (0 = any(p.polroles) or exists (select 1 from pg_roles r where r.oid = any(p.polroles) and r.rolname = 'anon'));
  perform pg_temp.r('S4 no policy applies to PUBLIC or anon', n = 0, n::text);

  -- S5 insert/update policies carry WITH CHECK
  select string_agg(c.relname || '.' || p.polname, ', ') into v from pg_policy p join pg_class c on c.oid = p.polrelid join pg_namespace s on s.oid = c.relnamespace
   where s.nspname in ('app','public') and p.polcmd in ('a','w') and p.polwithcheck is null;
  perform pg_temp.r('S5 every INSERT/UPDATE policy has WITH CHECK', v is null, v);

  -- S6 anon holds no table privilege and no function execute in app/public
  select string_agg(distinct table_schema || '.' || table_name, ', ') into v from information_schema.role_table_grants
   where grantee = 'anon' and table_schema in ('app','public');
  perform pg_temp.r('S6 anon has no table privileges in app/public', v is null, v);
  select string_agg(p.proname, ', ') into v from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname = 'app' and has_function_privilege('anon', p.oid, 'execute');
  perform pg_temp.r('S7 anon cannot execute any function in schema app', v is null, left(v, 300));
  perform pg_temp.r('S7b anon has no USAGE on schema app', not has_schema_privilege('anon', 'app', 'usage'));

  -- S8 SECURITY DEFINER functions pin search_path
  select string_agg(p.proname, ', ') into v from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname in ('app','public') and p.prosecdef and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) cfg where cfg like 'search_path=%');
  perform pg_temp.r('S8 every SECURITY DEFINER function pins search_path', v is null, left(v, 300));

  -- S9 PUBLIC may not execute definer functions (grants must be explicit)
  select string_agg(p.proname, ', ') into v from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname = 'app' and p.prosecdef and exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a where a.grantee = 0 and a.privilege_type = 'EXECUTE');
  perform pg_temp.r('S9 no SECURITY DEFINER function is executable by PUBLIC', v is null, left(v, 300));

  -- S10 trigger functions not executable by authenticated
  select string_agg(p.proname, ', ') into v from pg_proc p join pg_namespace s on s.oid = p.pronamespace
   where s.nspname = 'app' and p.prorettype = 'trigger'::regtype and has_function_privilege('authenticated', p.oid, 'execute');
  perform pg_temp.r('S10 no trigger function is executable by authenticated', v is null, left(v, 300));

  -- S11 append-only / system tables: authenticated has no UPDATE or DELETE on the audit and ledger tables
  select string_agg(table_name || ':' || privilege_type, ', ') into v from information_schema.role_table_grants
   where grantee = 'authenticated' and table_schema = 'app'
     and table_name in ('audit_log','access_log','leave_ledger','login_events','email_outbox') and privilege_type in ('UPDATE','DELETE','TRUNCATE');
  perform pg_temp.r('S11 authenticated cannot UPDATE/DELETE/TRUNCATE audit, access, ledger, login, outbox tables', v is null, v);

  -- S12 authenticated has no TRUNCATE / REFERENCES / TRIGGER anywhere
  select string_agg(distinct table_name, ', ') into v from information_schema.role_table_grants
   where grantee = 'authenticated' and table_schema in ('app','public') and privilege_type in ('TRUNCATE','TRIGGER','REFERENCES');
  perform pg_temp.r('S12 authenticated has no TRUNCATE/TRIGGER/REFERENCES', v is null, left(v, 300));

  -- S13 nothing in the public schema
  select count(*) into n from pg_class c join pg_namespace s on s.oid = c.relnamespace where s.nspname = 'public' and c.relkind in ('r','p','v','m');
  perform pg_temp.r('S13 no application tables/views in public (Data API surface)', n = 0, n::text);

  -- S14 views in app are security_invoker (or none exist)
  select string_agg(c.relname, ', ') into v from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'app' and c.relkind = 'v' and not coalesce((select option_value = 'true' from pg_options_to_table(c.reloptions) where option_name = 'security_invoker'), false);
  perform pg_temp.r('S14 every view in app is security_invoker', v is null, v);

  -- S15 storage buckets are all private, with size limits
  select string_agg(id, ', ') into v from storage.buckets where public;
  perform pg_temp.r('S15 no public storage bucket', v is null, v);
  select string_agg(id, ', ') into v from storage.buckets where file_size_limit is null;
  perform pg_temp.r('S16 every bucket has a file size limit', v is null, v);
  select string_agg(id, ', ') into v from storage.buckets where allowed_mime_types is null;
  perform pg_temp.r('S17 every bucket restricts mime types', v is null, v);

  -- S18 storage.objects policies: none for anon / public
  select count(*) into n from pg_policy p join pg_class c on c.oid = p.polrelid join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'storage' and c.relname = 'objects' and (0 = any(p.polroles) or exists (select 1 from pg_roles r where r.oid = any(p.polroles) and r.rolname = 'anon'));
  perform pg_temp.r('S18 no storage.objects policy for anon/PUBLIC', n = 0, n::text);

  -- S19 sensitive columns exist only as ciphertext (bytea / *_enc) — no plaintext NRIC / bank account columns
  select string_agg(table_name || '.' || column_name, ', ') into v from information_schema.columns
   where table_schema = 'app' and column_name ~* '^(mykad|nric|ic_no|bank_account(_no|_number)?|account_no|account_number|tax_no)$'
     and data_type not in ('bytea');
  perform pg_temp.r('S19 identifier / bank-account columns are not stored as plaintext', v is null, v);

  -- S19b ADR-0003: MyKad numbers exist only as ciphertext. socso_no defaults to the MyKad at create (src/server/actions/employees.ts), which would
  -- write a plaintext 12-digit MyKad into a plaintext column. Counts only; values are never selected.
  select count(*) into n from app.employee_statutory_profiles where socso_no ~ '^[0-9]{12}$';
  perform pg_temp.r('S19b no MyKad-shaped (12-digit) value in the plaintext socso_no column', n = 0, n || ' row(s)');

  -- S20 security settings: report posture (D32 accepted on dev; must be ON for production)
  select format('mfa_required_privileged=%s, idle_emp=%s, idle_priv=%s', mfa_required_privileged, idle_timeout_min_employee, idle_timeout_min_privileged) into v from app.security_settings where id = 1;
  perform pg_temp.r('S20 security settings posture (informational: dev runs MFA off per D32)', true, v);
end $$;

select test, pass, detail from t_results order by id;
select count(*) filter (where pass) as passed, count(*) filter (where not pass) as failed from t_results;
rollback;
