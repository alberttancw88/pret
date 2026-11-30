-- PRET W3-002 · 02 — restricted database logins for the web tier (security review H2, ADR-0002, D37d).
-- NO PASSWORDS IN THIS FILE. The Delivery Lead sets each password once, outside git (SQL editor):
--   alter role pret_app  with password '<long random>';
--   alter role pret_jobs with password '<long random>';
-- and connects through the Supavisor transaction pooler (port 6543) as  pret_app.<project-ref> / pret_jobs.<project-ref>.
--
-- pret_app  (DATABASE_URL, every interactive request): LOGIN, NOINHERIT, NOBYPASSRLS, not superuser, owns nothing,
--           holds no privilege of its own; its only membership is `authenticated` (SET only), so every query runs
--           after `SET LOCAL ROLE authenticated` under RLS (withUserTx). It cannot become service_role, postgres or
--           an audit role, cannot ALTER any table and cannot switch RLS off.
-- pret_jobs (JOBS_DATABASE_URL, withJobTx: sign-in bookkeeping, invite acceptance, the daily Vercel job): LOGIN,
--           NOINHERIT, NOBYPASSRLS itself; its only membership is `service_role` (SET only) — BYPASSRLS for system
--           writes, but not an owner: it cannot ALTER tables, disable triggers or touch the audit tables' rules.
-- postgres  stays for migrations and pg_cron only (never in Vercel). Its SET membership of audit_owner is removed.

alter role pret_app  with login noinherit nobypassrls connection limit 40;
alter role pret_jobs with login noinherit nobypassrls connection limit 20;

-- postgres no longer becomes audit_owner (the role that may delete audit rows past retention). The ADMIN-only
-- membership Supabase created with the role (grantor supabase_admin, no INHERIT, no SET) cannot be removed by postgres;
-- re-granting SET is the break-glass path and needs Albert's approval (D37).
revoke audit_owner from postgres;

-- Guard rails: fail the migration if either login could escalate.
do $$
declare r record; v_bad text := '';
begin
  for r in select rolname, rolsuper, rolbypassrls, rolcreaterole, rolcreatedb, rolreplication, rolinherit, rolcanlogin
             from pg_roles where rolname in ('pret_app', 'pret_jobs') loop
    if r.rolsuper or r.rolbypassrls or r.rolcreaterole or r.rolcreatedb or r.rolreplication or r.rolinherit or not r.rolcanlogin then
      v_bad := v_bad || r.rolname || ' attributes; ';
    end if;
  end loop;
  -- memberships: exactly authenticated (pret_app) / service_role (pret_jobs), SET only, no ADMIN
  if exists (select 1 from pg_auth_members m join pg_roles g on g.oid = m.roleid join pg_roles u on u.oid = m.member
              where u.rolname = 'pret_app' and (g.rolname <> 'authenticated' or m.admin_option or m.inherit_option)) then
    v_bad := v_bad || 'pret_app membership; ';
  end if;
  if exists (select 1 from pg_auth_members m join pg_roles g on g.oid = m.roleid join pg_roles u on u.oid = m.member
              where u.rolname = 'pret_jobs' and (g.rolname <> 'service_role' or m.admin_option or m.inherit_option)) then
    v_bad := v_bad || 'pret_jobs membership; ';
  end if;
  -- nothing owned, no privilege granted to the login roles themselves
  if exists (select 1 from pg_class c where c.relowner in (select oid from pg_roles where rolname in ('pret_app','pret_jobs')))
     or exists (select 1 from pg_proc p where p.proowner in (select oid from pg_roles where rolname in ('pret_app','pret_jobs')))
     or exists (select 1 from pg_namespace n where n.nspowner in (select oid from pg_roles where rolname in ('pret_app','pret_jobs'))) then
    v_bad := v_bad || 'ownership; ';
  end if;
  if exists (select 1 from information_schema.role_table_grants where grantee in ('pret_app','pret_jobs'))
     or exists (select 1 from information_schema.role_routine_grants where grantee in ('pret_app','pret_jobs')) then
    v_bad := v_bad || 'direct grants; ';
  end if;
  if pg_has_role('postgres', 'audit_owner', 'SET') then
    v_bad := v_bad || 'postgres can still SET ROLE audit_owner; ';
  end if;
  if v_bad <> '' then
    raise exception 'W3-002 H2 guard failed: %', v_bad;
  end if;
end $$;
