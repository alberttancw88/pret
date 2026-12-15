// Release 1.0 simplification — decision D40 (Albert, 14/12/2026: "keep this system simpler to
// use, and do not overscope"). These screens are built but HIDDEN for R1.0: absent from the
// nav and quick links, their routes answer 404 (middleware) and their Server Actions refuse
// (server/lib/r10-scope). Nothing is deleted — set R10_SIMPLIFIED to false to bring them back.
//
// Server-safe and client-safe: no React, no server imports.

/** Typed `boolean` (not the literal `true`) so guarded code is not narrowed away. */
export const R10_SIMPLIFIED: boolean = true;

/** Route prefixes hidden in R1.0 (a prefix also hides its sub-routes). */
export const R10_HIDDEN_ROUTES: readonly string[] = [
  // Leave
  '/my/leave/credits',
  '/leave/credits',
  '/approvals/credits',
  '/leave/delegations',
  '/leave/overrides',
  '/leave/setup/workflows',
  // Claims
  '/claims/bulk',
  '/claims/late-overrides',
  // Employees
  '/employees/bulk-update',
  // Organisation
  '/organisation/cost-centres',
  '/organisation/groups',
  '/organisation/grades',
  '/organisation/locations',
  '/org-chart',
  // System
  '/notifications/templates',
  '/audit/access-review',
  // Reports
  '/reports/replacement-leave',
];

/** True when `pathname` is (or is under) a route hidden in R1.0. */
export function isR10Hidden(pathname: string): boolean {
  if (!R10_SIMPLIFIED) return false;
  const path = pathname.split('?')[0]!.replace(/\/+$/, '') || '/';
  return R10_HIDDEN_ROUTES.some((p) => path === p || path.startsWith(p + '/'));
}

export const R10_HIDDEN_MESSAGE = 'This feature is not part of Release 1.0.';
