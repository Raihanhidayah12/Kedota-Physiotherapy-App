-- Ensure membership benefit vouchers (source = 'membership') belonging to
-- expired user_memberships are marked 'expired' automatically, while
-- point-redeemed ('reward') and starter vouchers remain active until valid_until.
create or replace function public._sync_user_membership(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_mbr public.user_memberships%rowtype;
  v_duration integer := 60;
  v_max_cycles integer := 2;
  v_cycle integer := 1;
  v_free_id uuid;
  v_disc15_id uuid;
  v_ship_id uuid;
  v_i integer;
begin
  if p_user_id is null then
    return;
  end if;

  update public.user_memberships
  set status = 'expired'
  where user_id = p_user_id
    and status = 'active'
    and valid_until < current_date;

  -- Expire unused monthly benefit vouchers tied to expired memberships.
  update public.user_vouchers uv
  set status = 'expired'
  from public.user_memberships um
  where uv.membership_id = um.id
    and uv.user_id = p_user_id
    and uv.source = 'membership'
    and uv.status = 'active'
    and um.status = 'expired';

  select *
  into v_mbr
  from public.user_memberships
  where user_id = p_user_id
    and status = 'active'
    and valid_until >= current_date
  order by valid_until desc, created_at desc
  limit 1;

  if not found then
    return;
  end if;

  select coalesce(duration_days, 60)
  into v_duration
  from public.membership_plans
  where code = v_mbr.plan_code;

  v_max_cycles := greatest(ceil(v_duration::numeric / 30.0)::integer, 1);
  v_cycle := least(
    greatest(floor((current_date - v_mbr.starts_at)::numeric / 30.0)::integer + 1, 1),
    v_max_cycles
  );

  if v_mbr.last_synced_cycle >= v_cycle then
    return;
  end if;

  -- Expire prior cycle's unused monthly benefit vouchers when moving to next cycle.
  if v_mbr.last_synced_cycle > 0 then
    update public.user_vouchers
    set status = 'expired'
    where user_id = p_user_id
      and membership_id = v_mbr.id
      and cycle_index < v_cycle
      and status = 'active';
  end if;

  select id into v_free_id from public.reward_vouchers where code = 'KDTMBR_FREE' limit 1;
  select id into v_disc15_id from public.reward_vouchers where code = 'KDTMBR_DISC15' limit 1;
  select id into v_ship_id from public.reward_vouchers where code = 'KDTMBR_SHIP' limit 1;

  if v_free_id is not null and not exists (
    select 1 from public.user_vouchers
    where user_id = p_user_id
      and membership_id = v_mbr.id
      and cycle_index = v_cycle
      and voucher_id = v_free_id
  ) then
    insert into public.user_vouchers (
      user_id, voucher_id, status, redeemed_points, source, membership_id, cycle_index, batch_total
    ) values (
      p_user_id, v_free_id, 'active', 0, 'membership', v_mbr.id, v_cycle, 1
    );
  end if;

  if v_disc15_id is not null and not exists (
    select 1 from public.user_vouchers
    where user_id = p_user_id
      and membership_id = v_mbr.id
      and cycle_index = v_cycle
      and voucher_id = v_disc15_id
  ) then
    for v_i in 1..4 loop
      insert into public.user_vouchers (
        user_id, voucher_id, status, redeemed_points, source, membership_id, cycle_index, batch_total
      ) values (
        p_user_id, v_disc15_id, 'active', 0, 'membership', v_mbr.id, v_cycle, 4
      );
    end loop;
  end if;

  if v_ship_id is not null and not exists (
    select 1 from public.user_vouchers
    where user_id = p_user_id
      and membership_id = v_mbr.id
      and cycle_index = v_cycle
      and voucher_id = v_ship_id
  ) then
    for v_i in 1..4 loop
      insert into public.user_vouchers (
        user_id, voucher_id, status, redeemed_points, source, membership_id, cycle_index, batch_total
      ) values (
        p_user_id, v_ship_id, 'active', 0, 'membership', v_mbr.id, v_cycle, 4
      );
    end loop;
  end if;

  update public.user_memberships
  set last_synced_cycle = v_cycle
  where id = v_mbr.id;
end;
$$;

revoke all on function public._sync_user_membership(uuid) from public, anon, authenticated;
