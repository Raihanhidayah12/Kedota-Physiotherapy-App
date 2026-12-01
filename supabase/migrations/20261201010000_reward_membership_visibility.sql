-- Keep membership-exclusive vouchers visible in the Rewards catalog for all
-- users (so non-members are prompted & redirected to the Membership tab), while
-- still enforcing active membership server-side on redeem_reward_voucher().

update public.reward_vouchers
set requires_membership = true
where category = 'membership'
  and is_catalog_redeemable = true;

create or replace function public.get_reward_summary()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_points integer;
  v_completed integer;
  v_tier text;
  v_next_tier text;
  v_needed integer;
  v_has_membership boolean := false;
  v_catalog jsonb;
  v_owned jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  perform public._sync_user_rewards(v_uid);
  perform public._sync_user_membership(v_uid);

  select exists(
    select 1
    from public.user_memberships
    where user_id = v_uid
      and status = 'active'
      and valid_until >= current_date
  ) into v_has_membership;

  select greatest(coalesce(sum(points_delta), 0), 0)::integer
  into v_points
  from public.reward_point_events
  where user_id = v_uid;

  select count(*)::integer
  into v_completed
  from public.appointments
  where booker_id = v_uid
    and appointment_status = 'completed';

  if v_completed >= 8 then
    v_tier := 'platinum';
    v_next_tier := 'platinum';
    v_needed := 0;
  elsif v_completed >= 5 then
    v_tier := 'gold';
    v_next_tier := 'platinum';
    v_needed := 8 - v_completed;
  elsif v_completed >= 2 then
    v_tier := 'silver';
    v_next_tier := 'gold';
    v_needed := 5 - v_completed;
  else
    v_tier := 'bronze';
    v_next_tier := 'silver';
    v_needed := 2 - v_completed;
  end if;

  -- Return all active catalog vouchers including requires_membership = true so
  -- non-members can preview VIP rewards and be redirected to Membership tab.
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', rv.id,
        'code', rv.code,
        'category', rv.category,
        'discount_percent', rv.discount_percent,
        'max_discount_amount', rv.max_discount_amount,
        'min_therapy_count', rv.min_therapy_count,
        'max_therapy_count', rv.max_therapy_count,
        'custom_label', rv.custom_label,
        'requires_membership', rv.requires_membership,
        'points_cost', rv.points_cost,
        'total_quota', rv.total_quota,
        'remaining_quota', greatest(
          rv.total_quota - (
            select count(*)::integer
            from public.user_vouchers uv
            where uv.user_id = v_uid
              and uv.voucher_id = rv.id
              and uv.redeemed_points > 0
          ),
          0
        ),
        'valid_until', rv.valid_until::text
      )
      order by rv.category, rv.points_cost, rv.code
    ),
    '[]'::jsonb
  )
  into v_catalog
  from public.reward_vouchers rv
  where rv.is_active = true
    and rv.valid_until >= current_date
    and rv.is_catalog_redeemable = true;

  v_owned := public._build_user_voucher_json(v_uid, null, null);

  return jsonb_build_object(
    'points_balance', v_points,
    'completed_sessions', v_completed,
    'tier', v_tier,
    'next_tier', v_next_tier,
    'sessions_to_next_tier', v_needed,
    'tier_valid_until', '2027-01-10',
    'has_active_membership', v_has_membership,
    'catalog', v_catalog,
    'owned_vouchers', v_owned
  );
end;
$$;
