import 'server-only';
import { sql, withJobTx } from '../db';
import { createSupabaseAdminClient } from '../auth/supabase';

// W3-002 M2 (security review M2, D33): purge Storage files whose retention has passed. Supabase forbids deleting
// storage.objects rows in SQL, so this runs in the daily Vercel job through the Storage API (secret key), then marks the
// registry row `deleted` (the row and its access-log history stay). Database-only clean-ups (expired download grants,
// rate-limit counters) and the audit seal / purge run in pg_cron (W3-002 migration).
//   Due: active files past retention_delete_after (e.g. import files, 30 days) · "My data" export files whose 7-day
//   availability has ended (D33) · upload intents never confirmed (pending_upload, expired > 1 day ago).
// Idempotent: Storage `remove` ignores objects that are already gone.

export type FilePurgeRun = { due: number; deleted: number; failed: number; skipped: 'no_secret_key' | 'error' | null };

type Due = { id: string; bucket: string; storage_path: string; reason: string };

export async function purgeExpiredFiles(limit = 200): Promise<FilePurgeRun> {
  const admin = createSupabaseAdminClient();
  if (!admin) return { due: 0, deleted: 0, failed: 0, skipped: 'no_secret_key' };
  let due: Due[];
  try {
    due = await withJobTx('retention-files', async (tx) =>
      (await sql<Due>`
        select f.id, f.bucket, f.storage_path,
               case when f.status = 'pending_upload' then 'retention: upload never confirmed'
                    when f.retention_delete_after is not null and f.retention_delete_after < app.today_myt() then 'retention: period ended'
                    else 'retention: data export no longer available' end as reason
          from app.files f
         where (f.status = 'active' and f.retention_delete_after is not null and f.retention_delete_after < app.today_myt())
            or (f.status = 'active' and exists (select 1 from app.export_jobs j join app.export_files x on x.id = j.result_export_file_id
                                                 where x.file_id = f.id and j.expires_at is not null and j.expires_at < now()))
            or (f.status = 'pending_upload' and f.upload_expires_at is not null and f.upload_expires_at < now() - interval '1 day')
         order by f.created_at limit ${limit}`.execute(tx)).rows);
  } catch {
    return { due: 0, deleted: 0, failed: 0, skipped: 'error' };
  }
  const run: FilePurgeRun = { due: due.length, deleted: 0, failed: 0, skipped: null };
  const byBucket = new Map<string, Due[]>();
  for (const d of due) byBucket.set(d.bucket, [...(byBucket.get(d.bucket) ?? []), d]);
  for (const [bucket, files] of byBucket) {
    const { error } = await admin.storage.from(bucket).remove(files.map((f) => f.storage_path));
    if (error) { run.failed += files.length; continue; }
    try {
      await withJobTx('retention-files', async (tx) => {
        for (const f of files) {
          await sql`update app.files set status = 'deleted', deleted_at = now(), deleted_reason = ${f.reason}
                     where id = ${f.id}::uuid and status in ('active', 'pending_upload')`.execute(tx);
        }
      });
      run.deleted += files.length;
    } catch {
      run.failed += files.length;
    }
  }
  return run;
}
