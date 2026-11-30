-- PRET W3-002 · 03 — L1 follow-up. The database definers that log access (owned by postgres: read_employee_sensitive,
-- payment_list_view, report_sensitive_rows, start_my_data_export, tg_file_grant_log) reached audit.write_access through
-- postgres' membership of `authenticated`; that grant was revoked in W3-002 · 01, so postgres gets its own EXECUTE.
-- Sessions (`authenticated`) still cannot call it — they log through audit.log_access.
set role audit_writer;
grant execute on function audit.write_access(app.audit_action, text, uuid, uuid[], text[], app.data_category[], text, text, int, uuid, uuid)
  to postgres;
reset role;
