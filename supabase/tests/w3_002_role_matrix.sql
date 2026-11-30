-- PRET W3-002 — GATE 3 fix round: H1 lockout at request time, H2 restricted logins, M1 / D37a not-own HR data,
-- D37b access-log rows SA only, M2 seals + schedules, L1 access-log writer, L2 helper caller checks, QA-D-01 SOCSO.
-- Runs entirely inside ONE transaction that is rolled back: no data is left behind.
-- Synthetic fixtures only (example.invalid emails, random UUIDs, random bytes as "ciphertext"). Run as the admin login:
--   DATABASE_CA_CERT_FILE=private/supabase-ca.crt node --env-file=.env.local supabase/tests/run.cjs supabase/tests/w3_002_role_matrix.sql
-- Output: one row per test (name, pass, detail) and a summary; every row must have pass = true.

begin;
update app.security_settings set mfa_required_privileged = true, idle_timeout_min_employee = 30, idle_timeout_min_privileged = 15,
                                 max_top_of_org = 5 where id = 1;

create temp table t_results (id serial primary key, test text not null, pass boolean not null, detail text);
create temp table fx (n text primary key, auth_id uuid, app_id uuid, emp_id uuid);
create temp table ids (k text primary key, id uuid);
grant select on fx, ids to authenticated;

create function pg_temp.r(p_test text, p_pass boolean, p_detail text default null) returns void
language sql as $$ insert into t_results (test, pass, detail) values (p_test, coalesce(p_pass, false), p_detail) $$;

create function pg_temp.login(p_sub uuid, p_aal text default 'aal2', p_sid uuid default null) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_sub, 'role', 'authenticated', 'aal', p_aal, 'session_id', coalesce(p_sid, gen_random_uuid()))::text, true);
  perform set_config('request.jwt.claim.sub', p_sub::text, true);
  execute 'set local role authenticated';
end $$;

create function pg_temp.err(p_sql text) returns text
language plpgsql as $$
begin
  execute p_sql;
  return 'no error';
exception when others then
  return sqlerrm;
end $$;

create function pg_temp.a(p_n text) returns uuid language sql as $$ select auth_id from fx where n = p_n $$;
create function pg_temp.e(p_n text) returns uuid language sql as $$ select emp_id from fx where n = p_n $$;
create function pg_temp.u(p_n text) returns uuid language sql as $$ select app_id from fx where n = p_n $$;

-- ---------------------------------------------------------------------------
-- Fixtures (system writes)
-- ---------------------------------------------------------------------------
with g as (insert into app.grades (code, name, rank) values ('W32G', 'W3-002 TEST grade', 989) returning id) insert into ids select 'grade', id from g;
with p as (insert into app.positions (code, title) values ('W32P', 'W3-002 TEST position') returning id) insert into ids select 'pos', id from p;
insert into ids select 'dept', id from app.departments where is_active order by code limit 1;
insert into ids select 'loc', id from app.work_locations where is_active order by name limit 1;
insert into ids select 'pat', id from app.working_patterns where is_active order by name limit 1;

create function pg_temp.mk_emp(p_id uuid, p_no text, p_mgr uuid, p_top boolean default false) returns void
language plpgsql as $$
begin
  insert into app.employees (id, employee_no, full_name, gender, work_email, mobile_phone, join_date, probation_months,
                             department_id, position_id, grade_id, manager_employee_id, work_location_id, work_state, working_pattern_id, status)
  values (p_id, p_no, 'Sample Employee ' || regexp_replace(p_no, '[^A-Za-z]', '', 'g'), 'female', lower(p_no) || '@example.invalid', '+60120000000',
          app.today_myt() - 400, 0, (select id from ids where k = 'dept'), (select id from ids where k = 'pos'), (select id from ids where k = 'grade'),
          p_mgr, (select id from ids where k = 'loc'), 'SGR', (select id from ids where k = 'pat'), 'confirmed');
  insert into app.employee_personal (employee_id, nric_enc, nric_last4, nric_bidx, date_of_birth, personal_email, res_addr_line1,
                                     res_postcode, res_city, res_state, continuous_service_date)
  values (p_id, extensions.gen_random_bytes(40), '0000', extensions.gen_random_bytes(32), date '1990-01-01',
          lower(p_no) || '.home@example.invalid', '1 Jalan Contoh', '50000', 'Kuala Lumpur', 'KUL', app.today_myt() - 400);
  insert into app.employee_sensitive (employee_id, religion) values (p_id, 'none');
  insert into app.employee_hr_private (employee_id, is_top_of_org) values (p_id, p_top);
  insert into app.employee_statutory_profiles (employee_id) values (p_id);
  insert into app.employee_statutory_employer_flags (employee_id) values (p_id);
  insert into app.employee_marital_history (employee_id, marital_status, effective_date) values (p_id, 'single', app.today_myt() - 400);
  insert into app.employee_emergency_contacts (employee_id, priority, name, relationship, mobile_phone)
  values (p_id, 1, 'Sample Contact', 'parent', '+60120000001');
end $$;

-- sa (top), adm (ADM, also an employee), mgr → emp1, emp2 (not mgr's), lck (locked employee)
insert into fx (n, auth_id, emp_id) values
  ('sa',   gen_random_uuid(), gen_random_uuid()), ('adm',  gen_random_uuid(), gen_random_uuid()),
  ('mgr',  gen_random_uuid(), gen_random_uuid()), ('emp1', gen_random_uuid(), gen_random_uuid()),
  ('emp2', gen_random_uuid(), gen_random_uuid()), ('lck',  gen_random_uuid(), gen_random_uuid());
select pg_temp.mk_emp(pg_temp.e('sa'),   'W32-SA',   null, true);
select pg_temp.mk_emp(pg_temp.e('adm'),  'W32-ADM',  pg_temp.e('sa'));
select pg_temp.mk_emp(pg_temp.e('mgr'),  'W32-MGR',  pg_temp.e('sa'));
select pg_temp.mk_emp(pg_temp.e('emp1'), 'W32-EMP1', pg_temp.e('mgr'));
select pg_temp.mk_emp(pg_temp.e('emp2'), 'W32-EMP2', pg_temp.e('sa'));
select pg_temp.mk_emp(pg_temp.e('lck'),  'W32-LCK',  pg_temp.e('sa'));
insert into auth.users (id, email, aud, role) select auth_id, 'pret-w32-' || n || '@example.invalid', 'authenticated', 'authenticated' from fx;
insert into app.app_users (auth_user_id, user_type, employee_id, login_email, display_name, status, access_start_date)
select f.auth_id, 'employee', f.emp_id, 'pret-w32-' || f.n || '@example.invalid', 'W32 Test ' || upper(f.n), 'active', app.today_myt() - 30 from fx f;
update fx set app_id = u.id from app.app_users u where u.login_email = 'pret-w32-' || fx.n || '@example.invalid';
insert into app.user_roles (user_id, role, granted_by) values (pg_temp.u('sa'), 'SA', '00000000-0000-0000-0000-000000000001');
insert into app.user_roles (user_id, role, granted_by) values (pg_temp.u('adm'), 'ADM', pg_temp.u('sa'));

-- HR data ABOUT the Admin (written by the system / another Admin): a note and HR-only documents (probation recommendations: catalog test M1p)
insert into app.hr_notes (employee_id, note_date, body) values (pg_temp.e('adm'), app.today_myt(), 'W32 note about the ADM');
insert into app.hr_notes (employee_id, note_date, body) values (pg_temp.e('emp2'), app.today_myt(), 'W32 note about EMP2');
insert into app.files (id, bucket, storage_path, subject, owner_employee_id, original_name, mime_type, size_bytes, status, created_by)
select gen_random_uuid(), 'employee-files', 'emp/' || f.emp_id || '/docs/w32/' || x || '.pdf', 'employee_document', f.emp_id, x || '.pdf',
       'application/pdf', 1000, 'active', pg_temp.u('sa')
  from fx f, unnest(array['adm-medical','adm-offer','emp2-memo']) x where f.n = split_part(x, '-', 1);
insert into ids select 'f_adm_med', id from app.files where storage_path like '%/docs/w32/adm-medical.pdf';
insert into ids select 'f_adm_offer', id from app.files where storage_path like '%/docs/w32/adm-offer.pdf';
insert into ids select 'f_emp2', id from app.files where storage_path like '%/docs/w32/emp2-memo.pdf';
insert into app.employee_documents (employee_id, category, title, file_id, visible_to_employee)
values (pg_temp.e('adm'), 'medical_report', 'W32 ADM medical', (select id from ids where k = 'f_adm_med'), false),
       (pg_temp.e('adm'), 'offer_letter', 'W32 ADM offer', (select id from ids where k = 'f_adm_offer'), true),
       (pg_temp.e('emp2'), 'other', 'W32 EMP2 memo', (select id from ids where k = 'f_emp2'), false);
insert into ids select 'd_adm_med', id from app.employee_documents where title = 'W32 ADM medical';
insert into ids select 'd_emp2', id from app.employee_documents where title = 'W32 EMP2 memo';
-- access-log rows about EMP2 and about the ADM (as SA)
select pg_temp.login(pg_temp.a('sa'));
select audit.log_access('reveal', 'employee', pg_temp.e('emp2'), array[pg_temp.e('emp2')], array['nric'], array['identity']::app.data_category[], 'W32 test');
select audit.log_access('export', 'employee_documents', null, array[pg_temp.e('adm')], '{}', '{}', null, null, 1);
reset role;

-- ===========================================================================
-- H1. A locked account is not signed in on any request
-- ===========================================================================
do $$ declare v_sid uuid := gen_random_uuid(); c_before int; c_after int; u_before uuid; u_after uuid; st text; ended text; st2 text;
begin
  perform pg_temp.login(pg_temp.a('lck'), 'aal1', v_sid);
  u_before := app.current_app_user_id();
  select status into st from app.touch_session(null, null);
  select count(*) into c_before from app.employees where id = pg_temp.e('lck');
  reset role;
  update app.app_users set locked_until = now() + interval '30 minutes' where id = pg_temp.u('lck');
  perform pg_temp.login(pg_temp.a('lck'), 'aal1', v_sid);
  u_after := app.current_app_user_id();
  select count(*) into c_after from app.employees where id = pg_temp.e('lck');
  select status into st2 from app.touch_session(null, null);
  reset role;
  select end_reason into ended from app.app_sessions where session_id = v_sid;
  perform pg_temp.r('H1a unlocked user resolves and has a session', u_before is not null and st = 'ok' and c_before = 1, coalesce(st, '∅') || '/' || c_before);
  perform pg_temp.r('H1b locked_until > now(): current_app_user_id() is null', u_after is null, coalesce(u_after::text, 'null'));
  perform pg_temp.r('H1c locked user reads nothing (RLS helpers)', c_after = 0, c_after::text);
  perform pg_temp.r('H1d touch_session reports locked and ends the session (no resume after the lock)', st2 = 'locked' and ended = 'locked', st2 || '/' || coalesce(ended, '∅'));
  update app.app_users set locked_until = now() - interval '1 minute' where id = pg_temp.u('lck');
  perform pg_temp.login(pg_temp.a('lck'), 'aal1');
  u_after := app.current_app_user_id();
  reset role;
  perform pg_temp.r('H1e an expired lock no longer blocks (new session)', u_after = pg_temp.u('lck'), coalesce(u_after::text, 'null'));
end $$;

-- ===========================================================================
-- M1 / D37a. The Admin's own HR-only data
-- ===========================================================================
do $$ declare c_notes int; c_notes_other int; c_rev int; e_ins text; c_upd int; c_hrp int; c_hrp_other int; c_hrp_upd int;
  c_prob int; c_docs_hr int; c_docs_vis int; e_doc text; c_doc_upd int; c_files int; can_med boolean; can_offer boolean; c_trail int;
  c_trail_other int; c_trail_access int; e_sd text;
begin
  perform pg_temp.login(pg_temp.a('adm'));
  select count(*) into c_notes from app.hr_notes where employee_id = pg_temp.e('adm');
  select count(*) into c_notes_other from app.hr_notes where employee_id = pg_temp.e('emp2');
  select count(*) into c_rev from app.hr_note_revisions where employee_id = pg_temp.e('adm');
  e_ins := pg_temp.err(format('insert into app.hr_notes (employee_id, note_date, body) values (%L, app.today_myt(), %L)', pg_temp.e('adm'), 'self note'));
  update app.hr_notes set body = 'edited' where employee_id = pg_temp.e('adm'); get diagnostics c_upd = row_count;
  select count(*) into c_hrp from app.employee_hr_private where employee_id = pg_temp.e('adm');
  select count(*) into c_hrp_other from app.employee_hr_private where employee_id = pg_temp.e('emp2');
  update app.employee_hr_private set offer_contract_ref = 'X' where employee_id = pg_temp.e('adm'); get diagnostics c_hrp_upd = row_count;
  select count(*) filter (where not visible_to_employee), count(*) filter (where visible_to_employee) into c_docs_hr, c_docs_vis
    from app.employee_documents where employee_id = pg_temp.e('adm');
  e_doc := pg_temp.err(format('insert into app.employee_documents (employee_id, category, title, file_id, visible_to_employee) values (%L, ''other'', ''x'', %L, false)',
                              pg_temp.e('adm'), (select id from ids where k = 'f_adm_offer')));
  update app.employee_documents set title = 'renamed' where id = (select id from ids where k = 'd_adm_med'); get diagnostics c_doc_upd = row_count;
  select count(*) into c_files from app.files where id = (select id from ids where k = 'f_adm_med');
  can_med := app.can_read_file((select id from ids where k = 'f_adm_med'));
  can_offer := app.can_read_file((select id from ids where k = 'f_adm_offer'));
  select count(*) into c_trail from audit.employee_trail(pg_temp.e('adm'), null, null);
  select count(*), count(*) filter (where source = 'access') into c_trail_other, c_trail_access from audit.employee_trail(pg_temp.e('emp2'), null, null);
  e_sd := pg_temp.err(format('insert into app.employee_separation_details (separation_id, employee_id, reason_category) values (gen_random_uuid(), %L, ''other'')', pg_temp.e('adm')));
  reset role;
  perform pg_temp.r('M1a ADM cannot read HR notes about themselves', c_notes = 0, c_notes::text);
  perform pg_temp.r('M1b ADM still reads HR notes about others', c_notes_other = 1, c_notes_other::text);
  perform pg_temp.r('M1c ADM cannot read own note revisions', c_rev = 0, c_rev::text);
  perform pg_temp.r('M1d ADM cannot add an HR note about themselves', e_ins like '%row-level security%', e_ins);
  perform pg_temp.r('M1e ADM cannot edit an HR note about themselves', c_upd = 0, c_upd::text);
  perform pg_temp.r('M1f ADM cannot read own HR-private row (reads others)', c_hrp = 0 and c_hrp_other = 1, c_hrp || '/' || c_hrp_other);
  perform pg_temp.r('M1g ADM cannot update own HR-private row', c_hrp_upd = 0, c_hrp_upd::text);
  perform pg_temp.r('M1i ADM sees only own employee-visible documents (HR-only hidden)', c_docs_hr = 0 and c_docs_vis = 1, c_docs_hr || '/' || c_docs_vis);
  perform pg_temp.r('M1j ADM cannot add a document to own record', e_doc like '%row-level security%', e_doc);
  perform pg_temp.r('M1k ADM cannot edit / deactivate own HR document', c_doc_upd = 0, c_doc_upd::text);
  perform pg_temp.r('M1l own HR-only file: no Admin row, no read grant; own visible offer letter still readable',
    c_files = 0 and not can_med and can_offer, c_files || '/' || can_med || '/' || can_offer);
  perform pg_temp.r('M1m activity trail of one''s own record is empty', c_trail = 0, c_trail::text);
  perform pg_temp.r('M1n separation details on own record refused', e_sd <> 'no error', e_sd);
  perform pg_temp.r('D37b-1 ADM trail of another employee has no access-log rows', c_trail_other > 0 and c_trail_access = 0, c_trail_other || '/' || c_trail_access);
end $$;

do $$ declare c_access int; c_notes int;
begin
  perform pg_temp.login(pg_temp.a('sa'));
  select count(*) filter (where source = 'access') into c_access from audit.employee_trail(pg_temp.e('emp2'), null, null);
  select count(*) into c_notes from app.hr_notes where employee_id = pg_temp.e('adm');
  reset role;
  perform pg_temp.r('D37b-2 SA trail of another employee includes access-log rows', c_access >= 1, c_access::text);
  perform pg_temp.r('M1o SA (not own) reads the HR note about the ADM', c_notes = 1, c_notes::text);
end $$;

-- Catalog: every HR-only policy carries the not-own clause (SELECT/INSERT/UPDATE)
do $$ declare n_missing int; v text;
begin
  select count(*), string_agg(tablename || '.' || policyname, ', ') into n_missing, v from pg_policies
   where schemaname = 'app'
     and tablename in ('hr_notes','hr_note_revisions','employee_hr_private','employee_separation_details','probation_recommendations','employee_documents')
     and cmd in ('SELECT','INSERT','UPDATE')
     and coalesce(qual, '') || coalesce(with_check, '') !~ 'current_employee_id';
  perform pg_temp.r('M1p every HR-only policy has the not-own clause', n_missing = 0, coalesce(v, 'none'));
end $$;

-- ===========================================================================
-- L1. Session-facing access-log writer
-- ===========================================================================
do $$ declare e_direct text; e_other text; e_reveal_other text; v_self text; v_mgr text; e_import text; v_adm text;
begin
  perform pg_temp.login(pg_temp.a('emp2'), 'aal1');
  e_direct := pg_temp.err(format('select audit.write_access(''reveal'', ''employee'', %L, array[%L]::uuid[], ''{}'', ''{}'')', pg_temp.e('emp1'), pg_temp.e('emp1')));
  e_other := pg_temp.err(format('select audit.log_access(''export'', ''x'', null, array[%L]::uuid[], ''{}'', ''{}'')', pg_temp.e('emp1')));
  e_reveal_other := pg_temp.err(format('select audit.log_access(''reveal'', ''employee'', %L, array[%L]::uuid[], array[''nric''], array[''identity'']::app.data_category[])', pg_temp.e('emp1'), pg_temp.e('emp1')));
  v_self := pg_temp.err(format('select audit.log_access(''reveal'', ''employee'', %L, array[%L]::uuid[], array[''nric''], array[''identity'']::app.data_category[], ''Own record'')', pg_temp.e('emp2'), pg_temp.e('emp2')));
  e_import := pg_temp.err('select audit.log_access(''import'', ''x'', null, ''{}'', ''{}'', ''{}'')');
  reset role;
  perform pg_temp.login(pg_temp.a('mgr'), 'aal1');
  v_mgr := pg_temp.err(format('select audit.log_access(''view_sensitive'', ''report:x'', null, array[%L]::uuid[], ''{}'', array[''health'']::app.data_category[])', pg_temp.e('emp1')));
  reset role;
  perform pg_temp.login(pg_temp.a('adm'));
  v_adm := pg_temp.err(format('select audit.log_access(''reveal'', ''employee'', %L, array[%L]::uuid[], array[''nric''], array[''identity'']::app.data_category[], ''W32'')', pg_temp.e('emp1'), pg_temp.e('emp1')));
  reset role;
  perform pg_temp.r('L1a a session cannot call audit.write_access directly', e_direct like '%permission denied%', e_direct);
  perform pg_temp.r('L1b EMP cannot log an event about another employee', e_other like '%PRET-ACC-403%', e_other);
  perform pg_temp.r('L1c EMP cannot forge a reveal of another employee''s value', e_reveal_other like '%PRET-ACC-403%', e_reveal_other);
  perform pg_temp.r('L1d EMP can log the reveal of their own value', v_self = 'no error', v_self);
  perform pg_temp.r('L1e non-Admin cannot log imports', e_import like '%PRET-ACC-403%', e_import);
  perform pg_temp.r('L1f MGR can log a team report view about a reportee', v_mgr = 'no error', v_mgr);
  perform pg_temp.r('L1g ADM can log a reveal about any employee', v_adm = 'no error', v_adm);
end $$;

-- ===========================================================================
-- L2. Helper caller checks
-- ===========================================================================
do $$ declare st_emp text; st_mgr text; st_adm text; p_emp boolean; p_adm boolean; p_self boolean; n_locked text; n_active text;
begin
  perform pg_temp.login(pg_temp.a('emp2'), 'aal1');
  select status::text into st_emp from app.employee_names(array[pg_temp.e('emp1')]);
  p_emp := app.user_has_privileged_role(pg_temp.u('adm'));
  p_self := app.user_has_privileged_role(pg_temp.u('emp2'));
  n_active := app.user_name(pg_temp.u('emp1'));
  reset role;
  perform pg_temp.login(pg_temp.a('mgr'), 'aal1');
  select status::text into st_mgr from app.employee_names(array[pg_temp.e('emp1')]);
  reset role;
  perform pg_temp.login(pg_temp.a('adm'));
  select status::text into st_adm from app.employee_names(array[pg_temp.e('emp2')]);
  p_adm := app.user_has_privileged_role(pg_temp.u('adm'));
  reset role;
  update app.app_users set locked_until = now() + interval '30 minutes' where id = pg_temp.u('lck');
  perform pg_temp.login(pg_temp.a('lck'), 'aal1');
  n_locked := app.user_name(pg_temp.u('emp1'));
  reset role;
  update app.app_users set locked_until = null where id = pg_temp.u('lck');
  perform pg_temp.r('L2a employee_names: EMP gets no employment status of a non-team employee', st_emp is null, coalesce(st_emp, 'null'));
  perform pg_temp.r('L2b employee_names: MGR gets the status of a reportee; ADM of anyone', st_mgr = 'confirmed' and st_adm = 'confirmed', coalesce(st_mgr, 'null') || '/' || coalesce(st_adm, 'null'));
  perform pg_temp.r('L2c user_has_privileged_role: EMP gets null for someone else, an answer for self', p_emp is null and p_self = false, coalesce(p_emp::text, 'null') || '/' || coalesce(p_self::text, 'null'));
  perform pg_temp.r('L2d user_has_privileged_role: ADM gets the answer', p_adm = true, coalesce(p_adm::text, 'null'));
  perform pg_temp.r('L2e user_name: active user gets the name; a locked (inactive) caller gets null', n_active is not null and n_locked is null, coalesce(n_locked, 'null'));
  perform pg_temp.r('L2f user_name works in system context (jobs)', app.user_name(pg_temp.u('emp1')) is not null, 'system');
end $$;

-- ===========================================================================
-- QA-D-01. SOCSO no. is never a plaintext MyKad
-- ===========================================================================
do $$ declare e_same text; e_unknown text; v_ok text; v_null text; c_missing int; v_audit text; e_upd_unrelated text;
begin
  update app.employee_personal set nric_last4 = '4321' where employee_id = pg_temp.e('emp1');
  perform pg_temp.login(pg_temp.a('adm'));
  e_same := pg_temp.err(format('update app.employee_statutory_profiles set socso_no = ''900101-14-4321'' where employee_id = %L', pg_temp.e('emp1')));
  v_ok := pg_temp.err(format('update app.employee_statutory_profiles set socso_no = ''A1234567'' where employee_id = %L', pg_temp.e('emp1')));
  v_null := pg_temp.err(format('update app.employee_statutory_profiles set socso_no = null where employee_id = %L', pg_temp.e('emp1')));
  select count(*) into c_missing from app.employee_completeness(array[pg_temp.e('emp1')]) x where 'socso_no' = any(x.missing_payroll);
  reset role;
  e_unknown := pg_temp.err(format('update app.employee_statutory_profiles set socso_no = ''900101145555'' where employee_id = %L', pg_temp.e('emp2')));
  perform pg_temp.r('Q1a a SOCSO no. equal to the MyKad (last 4 match) is refused', e_same like '%PRET-STAT-SOCSO-MYKAD%', e_same);
  perform pg_temp.r('Q1b a real SOCSO no. and a blank one are accepted', v_ok = 'no error' and v_null = 'no error', v_ok || '/' || v_null);
  perform pg_temp.r('Q1c blank SOCSO no. with a MyKad on file is not "missing" (same as MyKad)', c_missing = 0, c_missing::text);
  perform pg_temp.r('Q1d a 12-digit value that does not match the MyKad last 4 is accepted', e_unknown = 'no error', e_unknown);
  -- audit redaction: a MyKad-shaped value typed into another column never reaches audit_log
  update app.employee_personal set res_addr_line2 = '900101-14-4321' where employee_id = pg_temp.e('emp2');
  select a.changes -> 'res_addr_line2' ->> 1 into v_audit from audit.audit_log a
   where a.entity_type = 'employee_personal' and a.employee_id = pg_temp.e('emp2') order by a.id desc limit 1;
  perform pg_temp.r('Q1e audit_log redacts MyKad-shaped values', v_audit = '[redacted: MyKad]', coalesce(v_audit, 'null'));
  perform pg_temp.r('Q1f no plaintext MyKad-shaped socso_no remains (backfilled)',
    not exists (select 1 from app.employee_statutory_profiles sp join app.employee_personal p on p.employee_id = sp.employee_id
                 where sp.employee_id not in (select emp_id from fx) and sp.socso_no ~ '^[0-9]{12}$' and right(sp.socso_no, 4) = p.nric_last4), 'checked');
end $$;

-- ===========================================================================
-- M2. Seals, verification, schedules
-- ===========================================================================
do $$ declare e_today text; e_emp text; n_broken int; n_through date; jobs text[]; v jsonb;
begin
  e_today := pg_temp.err('select audit.seal_through((now() at time zone ''Asia/Kuala_Lumpur'')::date)');
  select coalesce(sum(cardinality(broken_days)), 0), min(sealed_through) into n_broken, n_through from audit.seal_status();
  select array_agg(jobname order by jobname) into jobs from cron.job where jobname in ('pret-audit-seal','pret-retention-daily','pret-audit-purge');
  v := app.run_retention_daily_job();
  perform pg_temp.login(pg_temp.a('adm'));
  e_emp := pg_temp.err('select * from audit.seal_status()');
  reset role;
  perform pg_temp.r('M2a only completed days can be sealed', e_today like '%PRET-AUDIT-SEAL%', e_today);
  perform pg_temp.r('M2b history back-sealed through at least yesterday−1 and the chain verifies', n_broken = 0 and n_through >= (now() at time zone 'Asia/Kuala_Lumpur')::date - 2,
    n_broken || ' broken, through ' || coalesce(n_through::text, '∅'));
  perform pg_temp.r('M2c seal, retention and audit-purge jobs are scheduled', cardinality(jobs) = 3, array_to_string(jobs, ','));
  perform pg_temp.r('M2d retention job runs', v ? 'file_access_grants', v::text);
  perform pg_temp.r('M2e seal verification is Super Admin only', e_emp like '%PRET-ACC-403%', e_emp);
end $$;

-- ===========================================================================
-- H2. Restricted database logins (catalog)
-- ===========================================================================
do $$ declare a record; j record; b_app text; b_jobs text;
begin
  select * into a from pg_roles where rolname = 'pret_app';
  select * into j from pg_roles where rolname = 'pret_jobs';
  perform pg_temp.r('H2a pret_app: LOGIN, NOINHERIT, NOBYPASSRLS, not superuser / createrole / createdb',
    a.rolcanlogin and not a.rolinherit and not a.rolbypassrls and not a.rolsuper and not a.rolcreaterole and not a.rolcreatedb, a.rolname);
  perform pg_temp.r('H2b pret_app can SET ROLE authenticated only (not service_role, postgres, audit roles)',
    pg_has_role('pret_app', 'authenticated', 'SET') and not pg_has_role('pret_app', 'service_role', 'MEMBER')
    and not pg_has_role('pret_app', 'postgres', 'MEMBER') and not pg_has_role('pret_app', 'audit_owner', 'MEMBER')
    and not pg_has_role('pret_app', 'audit_writer', 'MEMBER'), 'memberships');
  perform pg_temp.r('H2c pret_app has no table privilege of its own (NOINHERIT: only after SET ROLE authenticated)',
    not has_table_privilege('pret_app', 'app.employees', 'select') and not has_table_privilege('pret_app', 'app.hr_notes', 'select'), 'privileges');
  perform pg_temp.r('H2d pret_app owns nothing', not exists (select 1 from pg_class where relowner = a.oid) and not exists (select 1 from pg_proc where proowner = a.oid), 'ownership');
  perform pg_temp.r('H2e pret_jobs: LOGIN, NOINHERIT, NOBYPASSRLS itself, SET ROLE service_role only',
    j.rolcanlogin and not j.rolinherit and not j.rolbypassrls and not j.rolsuper and pg_has_role('pret_jobs', 'service_role', 'SET')
    and not pg_has_role('pret_jobs', 'postgres', 'MEMBER') and not pg_has_role('pret_jobs', 'audit_owner', 'MEMBER'), j.rolname);
  perform pg_temp.r('H2f postgres can no longer SET ROLE audit_owner', not pg_has_role('postgres', 'audit_owner', 'SET'), 'audit_owner');
  perform pg_temp.r('H2g no password-bearing statement in the migration history',
    not exists (select 1 from supabase_migrations.schema_migrations m, unnest(m.statements) s where s ~* 'password\s+''[^<]'), 'checked');
end $$;

select test, pass, detail from t_results order by id;
select count(*) filter (where pass) as passed, count(*) filter (where not pass) as failed from t_results;

rollback;
