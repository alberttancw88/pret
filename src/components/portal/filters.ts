// URL filter defaults for the portal lists. Plain module (no 'use client') so Server Component
// pages and client lists share the same values — a constant imported from a 'use client' module
// is only a client reference on the server (CT-D-01 / CT-D-02).
export const MY_HOLIDAY_FILTERS = { q: '', types: '' };
export const NOTIFICATION_FILTERS = { q: '', read: 'all', categories: '', dateFrom: '', dateTo: '' };
