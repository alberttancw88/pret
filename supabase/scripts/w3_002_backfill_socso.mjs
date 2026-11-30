// W3-002 QA-D-01 one-off backfill: clears every employee_statutory_profiles.socso_no that equals that employee's MyKad
// (NULL = "same as MyKad"). The comparison runs INSIDE Postgres against the MyKad blind index (HMAC-SHA256, same key and
// normalisation as src/server/crypto): no MyKad or SOCSO value is selected, decrypted, returned or printed — only the
// number of rows changed. The blind-index key is passed as a bound parameter and never printed.
//
//   DATABASE_CA_CERT_FILE=private/supabase-ca.crt node --env-file=.env.local supabase/scripts/w3_002_backfill_socso.mjs [--dry-run]
// Uses DATABASE_ADMIN_URL (falls back to DATABASE_URL): the update is a system write (actor 'system:w3-002-backfill').
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const fc = await import('../../src/server/crypto/field-crypto.ts');
const require = createRequire(path.join(process.cwd(), 'package.json'));
const { Client } = require('pg');

const raw = process.env.PRET_FIELD_KEY_V1;
if (!raw) { console.error('missing PRET_FIELD_KEY_V1'); process.exit(2); }
const v1 = fc.parseKey(raw, 'PRET_FIELD_KEY_V1');
const bik = process.env.PRET_BLIND_INDEX_KEY?.trim() ? fc.parseKey(process.env.PRET_BLIND_INDEX_KEY, 'PRET_BLIND_INDEX_KEY') : fc.deriveBlindIndexKey(v1);
const dryRun = process.argv.includes('--dry-run');

const url = new URL(process.env.DATABASE_ADMIN_URL || process.env.DATABASE_URL);
url.searchParams.delete('sslmode');
const client = new Client({ connectionString: url.toString(), ssl: { ca: fs.readFileSync(process.env.DATABASE_CA_CERT_FILE, 'utf8'), rejectUnauthorized: true } });
await client.connect();
try {
  await client.query('begin');
  await client.query(`select set_config('app.actor_label', 'system:w3-002-backfill', true),
                             set_config('app.reason', 'W3-002 QA-D-01: SOCSO no. equal to the MyKad cleared (stored as "same as MyKad")', true)`);
  // JS normalisation = value.replace(/[\s-]/g, '').toUpperCase(); the HMAC input is 'nric:' + normalised (field-crypto.blindIndex)
  const r = await client.query(
    `update app.employee_statutory_profiles sp set socso_no = null
       from app.employee_personal p
      where p.employee_id = sp.employee_id and sp.socso_no is not null and p.nric_bidx is not null
        and p.nric_bidx = extensions.hmac(convert_to('nric:' || upper(regexp_replace(sp.socso_no, '[\\s-]', '', 'g')), 'UTF8'), $1::bytea, 'sha256')`,
    [bik]);
  await client.query(dryRun ? 'rollback' : 'commit');
  console.log(`${dryRun ? 'DRY RUN (rolled back): would change' : 'Rows changed:'} ${r.rowCount}`);
} catch (e) {
  await client.query('rollback').catch(() => {});
  console.error('FAILED', e.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
