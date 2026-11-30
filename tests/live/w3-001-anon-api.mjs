// W3-001 — live probe of the Supabase Data API with the PUBLISHABLE (anon-equivalent) key only. Read-only GET/POST that must be refused.
// Run:  node --env-file=.env.local tests/live/w3-001-anon-api.mjs      (never prints env values; exit 1 on any failure)
// Not part of `npm test` (needs network + env).
const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
if (!url || !key) { console.error('NEXT_PUBLIC_SUPABASE_URL / NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY not set'); process.exit(2); }
const H = { apikey: key, Authorization: `Bearer ${key}` };
const results = [];
const check = (name, pass, detail = '') => { results.push(pass); console.log(`${pass ? 'PASS' : 'FAIL'}  ${name}${pass ? '' : `  -> ${detail}`}`); };
async function get(path, extra = {}) { const r = await fetch(`${url}${path}`, { headers: { ...H, ...extra } }); let t = ''; try { t = await r.text(); } catch {} return { status: r.status, text: t }; }

// Data API schemas: app is not exposed (D/ADR-0002); public has no tables. Anything returned must be an error, never rows.
for (const table of ['employees', 'employee_personal', 'leave_applications', 'claims', 'app_users', 'audit_log', 'user_roles']) {
  for (const schema of ['app', 'public']) {
    const r = await get(`/rest/v1/${table}?select=*&limit=1`, schema === 'app' ? { 'Accept-Profile': 'app' } : {});
    const rows = (() => { try { const j = JSON.parse(r.text); return Array.isArray(j) ? j.length : -1; } catch { return -1; } })();
    check(`anon GET ${schema}.${table} returns no rows (status ${r.status})`, rows <= 0 && r.status >= 400 || rows === 0, r.text.slice(0, 120));
  }
}
const rpc = await fetch(`${url}/rest/v1/rpc/is_admin`, { method: 'POST', headers: { ...H, 'Content-Type': 'application/json', 'Content-Profile': 'app' }, body: '{}' });
check(`anon RPC app.is_admin is refused (status ${rpc.status})`, rpc.status >= 400);
const ob = await get('/storage/v1/bucket');
check(`anon cannot list storage buckets (status ${ob.status})`, ob.status >= 400 || ob.text.trim() === '[]', ob.text.slice(0, 120));
const obj = await get('/storage/v1/object/list/employee-files', {});
check(`anon cannot list objects in a private bucket (status ${obj.status})`, obj.status >= 400 || obj.text.trim() === '[]', obj.text.slice(0, 120));
const admin = await get('/auth/v1/admin/users');
check(`anon cannot call the Auth admin API (status ${admin.status})`, admin.status >= 400, admin.text.slice(0, 120));
const signup = await fetch(`${url}/auth/v1/signup`, { method: 'POST', headers: { ...H, 'Content-Type': 'application/json' }, body: JSON.stringify({ email: 'qa-signup-probe@example.invalid', password: 'Probe-Only-0000!' }) });
const st = await signup.text();
check(`public sign-up is disabled (status ${signup.status})`, signup.status >= 400, st.slice(0, 160));
const bad = results.filter((x) => !x).length;
console.log(`SUMMARY passed=${results.length - bad} failed=${bad}`);
process.exit(bad ? 1 : 0);
