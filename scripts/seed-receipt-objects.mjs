// CT-D-11 — upload a synthetic receipt image to each seed claim file path that has no storage object, so the
// receipt viewer can be clicked through on pret-dev. Synthetic data only (scripts/fixtures-sample-receipt.jpg).
// List the paths with:  select storage_path from app.files f where storage_path like '%/claims/seed/%'
//                         and not exists (select 1 from storage.objects o where o.bucket_id = f.bucket and o.name = f.storage_path);
// Run:  node --env-file=.env.local scripts/seed-receipt-objects.mjs <path> [<path> …]
// Then: update app.files set size_bytes = <bytes printed below> where storage_path like '%/claims/seed/%';
import { readFileSync } from 'node:fs';
import { createClient } from '@supabase/supabase-js';

const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const key = process.env.SUPABASE_SECRET_KEY;
if (!url || !key) throw new Error('NEXT_PUBLIC_SUPABASE_URL and SUPABASE_SECRET_KEY are required (.env.local).');
if (!url.includes('uylqqcuozlunyyytghgi')) throw new Error('Refusing to run: this script is for pret-dev only.');
const paths = process.argv.slice(2).filter((p) => /^emp\/[0-9a-f-]{36}\/claims\/seed\/[0-9a-f-]{36}\.jpg$/.test(p));
if (!paths.length) throw new Error('Give one or more emp/<id>/claims/seed/<id>.jpg paths.');

const sb = createClient(url, key, { auth: { persistSession: false } });
const body = readFileSync(new URL('./fixtures-sample-receipt.jpg', import.meta.url));
let uploaded = 0;
for (const p of paths) {
  const { error } = await sb.storage.from('claim-files').upload(p, body, { contentType: 'image/jpeg', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw error;
  if (!error) uploaded += 1;
}
console.log(`Uploaded ${uploaded} of ${paths.length}; file size ${body.length} bytes.`);
