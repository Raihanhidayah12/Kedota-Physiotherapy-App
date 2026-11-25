-- Project cycle-accurate validity dates on membership benefit vouchers
-- (source = 'membership') instead of leaking the catalog template date (2027-06-30).
-- Cycle 1 expires at least(starts_at + 30 days, valid_until), Cycle 2 expires at valid_until.
create or replace function public._build_user_voucher_json(
  p_user_id uuid,
  p_only_membership_id uuid default null,
  p_only_cycle integer default null
)
returns jsonb
language sql
security definer
set search_path = public
as $$
  with batch_counts as (
    select
      uv.voucher_id,
      uv.source,
      uv.membership_id,
      uv.cycle_index,
      count(*)::integer as total_count,
      count(*) filter (where uv.status = 'used')::integer as used_count,
      count(*) filter (where uv.status = 'active')::integer as remaining_count
    from public.user_vouchers uv
    where uv.user_id = p_user_id
      and (p_only_membership_id is null or uv.membership_id = p_only_membership_id)
      and (p_only_cycle is null or uv.cycle_index = p_only_cycle)
    group by uv.voucher_id, uv.source, uv.membership_id, uv.cycle_index
  )
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'user_voucher_id', uv.id,
        'voucher_id', rv.id,
        'code', rv.code,
        'category', rv.category,
        'discount_percent', rv.discount_percent,
        'max_discount_amount', rv.max_discount_amount,
        'min_therapy_count', rv.min_therapy_count,
        'max_therapy_count', rv.max_therapy_count,
        'custom_label', rv.custom_label,
        'points_cost', rv.points_cost,
        'valid_until', case
          when uv.source = 'membership' and um.id is not null then
            least(um.starts_at + (greatest(uv.cycle_index, 1) * 30), um.valid_until)::text
          else rv.valid_until::text
        end,
        'status', uv.status,
        'source', uv.source,
        'used_count', bc.used_count,
        'total_count', bc.total_count,
        'remaining_count', bc.remaining_count,
        'redeemed_at', uv.redeemed_at
      )
      order by
        case when rv.code = 'KDTMBR_FREE' then 0
             when rv.code = 'KDTMBR_DISC15' then 1
             when rv.code = 'KDTMBR_SHIP' then 2
             else 3 end,
        uv.redeemed_at desc,
        uv.id
    ),
    '[]'::jsonb
  )
  from public.user_vouchers uv
  join public.reward_vouchers rv on rv.id = uv.voucher_id
  left join public.user_memberships um on um.id = uv.membership_id
  join batch_counts bc
    on bc.voucher_id = uv.voucher_id
   and bc.source = uv.source
   and bc.membership_id is not distinct from uv.membership_id
   and bc.cycle_index = uv.cycle_index
  where uv.user_id = p_user_id
    and uv.status = 'active'
    and rv.valid_until >= current_date
    and (
      uv.source <> 'membership'
      or um.id is null
      or least(um.starts_at + (greatest(uv.cycle_index, 1) * 30), um.valid_until) >= current_date
    )
    and (p_only_membership_id is null or uv.membership_id = p_only_membership_id)
    and (p_only_cycle is null or uv.cycle_index = p_only_cycle);
$$;

revoke all on function public._build_user_voucher_json(uuid, uuid, integer) from public, anon, authenticated;
