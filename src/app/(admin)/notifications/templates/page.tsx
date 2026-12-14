import type { Metadata } from 'next';
import { requireUser } from '@/server/auth/current-user';
import { listNotificationTemplates } from '@/server/queries/notifications';
import NotificationTemplates from '@/components/notifications/NotificationTemplates';

export const metadata: Metadata = { title: 'Notification templates' };
export const dynamic = 'force-dynamic';

// A16 · S-AC-13 · /notifications/templates — Super Admin only (list, view, edit); CT-D-12.
// Search / filter / paging run in the browser over the full list (≈ 50 events, no personal data).
export default async function NotificationTemplatesPage() {
  await requireUser(['SA']);
  const rows = await listNotificationTemplates({});
  return <NotificationTemplates rows={rows} />;
}
