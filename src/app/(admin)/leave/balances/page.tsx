import type { Metadata } from 'next';
import { requireUser } from '@/server/auth/current-user';
import { listBalances } from '@/server/queries/leave';
import BalancesList from '@/components/leave/BalancesList';
import { balanceListParams } from '@/app/_lib/leave-params';
import { leaveFilterOptions } from '@/app/_lib/leave-options';
import Alert from '@mui/material/Alert';
import Stack from '@mui/material/Stack';
import { spValue, type SearchParamsRecord } from '@/lib/list-params';

export const metadata: Metadata = { title: 'Leave balances' };
export const dynamic = 'force-dynamic';

// L3 · S-LV-03 · /leave/balances — Admin and Super Admin (everyone).
export default async function BalancesPage({ searchParams }: { searchParams: Promise<SearchParamsRecord> }) {
  const user = await requireUser(['ADM', 'SA']);
  const sp = await searchParams;
  const params = balanceListParams(sp);
  const [data, options] = await Promise.all([listBalances(params), leaveFilterOptions(user)]);
  const list = <BalancesList data={data} params={params} options={options} scope="all" />;
  if (spValue(sp, 'from') !== 'ledger') return list;
  return (
    <Stack spacing={2}>
      <Alert severity="info">To see a balance ledger, choose the employee and select the Available figure for the leave type.</Alert>
      {list}
    </Stack>
  );
}
