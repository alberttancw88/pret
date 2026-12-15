import 'server-only';
import { sql, type Tx } from '../db';
import type { AuditAction, DataCategory } from '../db/types';

// Server-side access-log events (ADR-0008): reveals, exports, sensitive report columns and —
// for external administrators — every employee record opened (BR-ADM-22). The actor is taken
// from the session inside audit.write_access(); it is never a parameter.
// Data changes are logged by the database trigger audit.tg_log_change(), not here.

export interface AccessEvent {
  action: Extract<AuditAction, 'view_sensitive' | 'reveal' | 'download' | 'export' | 'import' | 'record_open'>;
  entityType: string;
  entityId?: string | null;
  entityRef?: string | null;
  employeeIds?: string[];
  fields?: string[];
  categories?: DataCategory[];
  reason?: string | null;
  recordCount?: number | null;
  fileId?: string | null;
  exportFileId?: string | null;
}

/**
 * Write one access-log row inside the caller's withUserTx transaction (before revealing data).
 * W3-002 L1: through audit.log_access — the session-facing writer that refuses rows a non-Admin could not have caused
 * (other people's records outside their team, reveals of someone else's value); audit.write_access is database-only.
 */
export async function writeAccess(tx: Tx, e: AccessEvent): Promise<void> {
  // CT-D-19: an employee-record entry without a reference gets the employee no., so the
  // Super Admin sees whose data it was and can search the log by it (e.g. "SMP-03").
  if (!e.entityRef && e.entityType === 'employee' && e.entityId) {
    const no = (await sql<{ n: string | null }>`select employee_no as n from app.employees where id = ${e.entityId}::uuid`.execute(tx)).rows[0]?.n;
    if (no) e = { ...e, entityRef: no };
  }
  await sql`select audit.log_access(
      ${e.action}::app.audit_action, ${e.entityType}, ${e.entityId ?? null}::uuid,
      ${e.employeeIds ?? []}::uuid[], ${e.fields ?? []}::text[], ${e.categories ?? []}::app.data_category[],
      ${e.reason ?? null}, ${e.entityRef ?? null}, ${e.recordCount ?? null}::int,
      ${e.fileId ?? null}::uuid, ${e.exportFileId ?? null}::uuid)`.execute(tx);
}

/** BR-ADM-22: external administrators' record opens are always logged. */
export async function logRecordOpen(
  tx: Tx,
  user: { isExternal: boolean },
  entityType: string,
  entityId: string,
  employeeId: string | null,
): Promise<void> {
  if (!user.isExternal) return;
  await writeAccess(tx, {
    action: 'record_open',
    entityType,
    entityId,
    employeeIds: employeeId ? [employeeId] : [],
  });
}

/**
 * W2-006 G8 (FR-G-02, EC-PRT-03, US-ADMIN-020/021): a direct URL to a record the caller may not see (or that does not
 * exist — same response, no leakage) is logged once, as action 'record_open' with a "Denied: …" reason (the pattern
 * W2-003 introduced for non-reportee team URLs). Only detail-by-reference queries and role denials call this, so
 * ordinary navigation never writes a row.
 */
export async function logDenied(tx: Tx, entityType: string, entityRef: string, reason = 'Denied: not found or no access'): Promise<void> {
  await writeAccess(tx, { action: 'record_open', entityType, entityRef: entityRef.slice(0, 40), reason });
}
