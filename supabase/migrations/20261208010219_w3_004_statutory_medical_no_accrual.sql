-- W3-004 (CT-D-10): Sick and Hospitalisation leave never accrue month by month.
-- Employment Act 1955 s60F gives the full yearly sick / hospitalisation entitlement; the company
-- accrual policy (leave_policy.entitlement_method) applies to Annual and other banded types only.
-- Joiners and leavers are still pro-rated (full_pro_rated), as before.
create or replace function app.entitlement_method_for(p_type_id uuid, p_join date, p_year int) returns app.accrual_method
language sql stable security definer set search_path = '' as $$
  select case when cat in ('sick','hospitalisation') and m in ('accrual_pro_rata','accrual_first_year_then_full')
                then 'full_pro_rated'::app.accrual_method
              when m = 'accrual_first_year_then_full'
                then (case when extract(year from p_join)::int = p_year then 'accrual_pro_rata' else 'full_pro_rated' end)::app.accrual_method
              else m end
    from (select t.category::text as cat,
                 case when t.accrual_override = 'policy_default' then p.entitlement_method else t.accrual_override end as m
            from app.leave_types t cross join app.leave_policy p where t.id = p_type_id and p.id = 1) x
$$;
