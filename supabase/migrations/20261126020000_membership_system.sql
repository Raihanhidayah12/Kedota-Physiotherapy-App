-- Real database schema for Kedota Care VIP Membership, monthly benefit vouchers,
-- and real-time savings tracking integrated with public.reward_vouchers / user_vouchers.

create table if not exists public.membership_plans (
  code text primary key,
  name text not null,
  subtitle text not null,
  price_amount integer not null,
  tax_percent integer not null default 11,
  duration_days integer not null default 60,
  potential_monthly_savings integer not null default 400000,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint membership_plans_price_check check (price_amount > 0),
  constraint membership_plans_tax_check check (tax_percent between 0 and 100),
  constraint membership_plans_duration_check check (duration_days > 0)
);

create table if not exists public.user_memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  plan_code text not null references public.membership_plans (code),
  status text not null default 'active',
  payment_method text not null default 'qris',
  base_price integer not null,
  tax_amount integer not null,
  total_amount integer not null,
  starts_at date not null default current_date,
  valid_until date not null,
  last_synced_cycle integer not null default 0,
  created_at timestamptz not null default now(),
  constraint user_memberships_status_check
    check (status in ('active', 'expired', 'cancelled'))
);

create index if not exists user_memberships_user_status_idx
  on public.user_memberships (user_id, status, valid_until desc);

alter table public.membership_plans enable row level security;
alter table public.user_memberships enable row level security;

drop policy if exists membership_plans_select_active on public.membership_plans;
create policy membership_plans_select_active on public.membership_plans
for select to authenticated
using (is_active = true);

drop policy if exists user_memberships_select_own on public.user_memberships;
create policy user_memberships_select_own on public.user_memberships
for select to authenticated
using (user_id = (select auth.uid()));

revoke all on public.membership_plans, public.user_memberships
  from anon, authenticated;
grant select on public.membership_plans, public.user_memberships
  to authenticated;
grant all on public.membership_plans, public.user_memberships
  to service_role;

-- Extend reward_vouchers and user_vouchers to support monthly membership benefit
-- vouchers, VIP-exclusive reward catalog entries, max therapy count, and batch tracking.
alter table public.reward_vouchers
  add column if not exists is_catalog_redeemable boolean not null default true,
  add column if not exists requires_membership boolean not null default false,
  add column if not exists max_therapy_count integer,
  add column if not exists custom_label text;

alter table public.user_vouchers
  add column if not exists source text not null default 'reward',
  add column if not exists membership_id uuid references public.user_memberships (id) on delete set null,
  add column if not exists cycle_index integer not null default 0,
  add column if not exists batch_total integer not null default 1;

create index if not exists user_vouchers_membership_cycle_idx
  on public.user_vouchers (user_id, membership_id, cycle_index, voucher_id);

-- Seed Kedota Care VIP plan matching Figma pricing (Rp 399.000 / 60 days, PPN 11%).
insert into public.membership_plans (
  code,
  name,
  subtitle,
  price_amount,
  tax_percent,
  duration_days,
  potential_monthly_savings,
  is_active
)
values (
  'kedota_care_vip',
  'Kedota Care VIP',
  'Satu membership untuk layanan Home Care maupun Klinik',
  399000,
  11,
  60,
  400000,
  true
)
on conflict (code) do update
set
  name = excluded.name,
  subtitle = excluded.subtitle,
  price_amount = excluded.price_amount,
  tax_percent = excluded.tax_percent,
  duration_days = excluded.duration_days,
  potential_monthly_savings = excluded.potential_monthly_savings,
  is_active = excluded.is_active;

-- Seed membership benefit templates (granted monthly upon VIP membership) and
-- VIP-exclusive reward catalog vouchers.
insert into public.reward_vouchers (
  code,
  category,
  discount_percent,
  max_discount_amount,
  min_therapy_count,
  max_therapy_count,
  points_cost,
  total_quota,
  valid_until,
  is_active,
  is_catalog_redeemable,
  requires_membership,
  custom_label
)
values
  ('KDTMBR_FREE', 'therapy', 100, 300000, 1, 1, 1, 0, date '2027-06-30', true, false, true, 'Gratis Terapi'),
  ('KDTMBR_DISC15', 'therapy', 15, 50000, 1, null, 1, 0, date '2027-06-30', true, false, true, null),
  ('KDTMBR_SHIP', 'shipping', 100, 40000, 1, null, 1, 0, date '2027-06-30', true, false, true, 'Gratis Ongkir'),
  ('KDTVIP_DISC25', 'therapy', 25, 100000, 1, null, 120, 4, date '2027-06-30', true, true, true, null),
  ('KDTVIP_SHIP', 'shipping', 100, 40000, 1, null, 80, 4, date '2027-06-30', true, true, true, 'Gratis Ongkir')
on conflict (code) do update
set
  category = excluded.category,
  discount_percent = excluded.discount_percent,
  max_discount_amount = excluded.max_discount_amount,
  min_therapy_count = excluded.min_therapy_count,
  max_therapy_count = excluded.max_therapy_count,
  points_cost = excluded.points_cost,
  total_quota = excluded.total_quota,
  valid_until = excluded.valid_until,
  is_active = excluded.is_active,
  is_catalog_redeemable = excluded.is_catalog_redeemable,
  requires_membership = excluded.requires_membership,
  custom_label = excluded.custom_label;

-- Internal helper: expire past memberships and issue monthly cycle benefit vouchers.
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

-- Helper: JSON projection of user_vouchers enriched with batch/usage counts.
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
        'valid_until', rv.valid_until::text,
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
  join batch_counts bc
    on bc.voucher_id = uv.voucher_id
   and bc.source = uv.source
   and bc.membership_id is not distinct from uv.membership_id
   and bc.cycle_index = uv.cycle_index
  where uv.user_id = p_user_id
    and uv.status = 'active'
    and rv.valid_until >= current_date
    and (p_only_membership_id is null or uv.membership_id = p_only_membership_id)
    and (p_only_cycle is null or uv.cycle_index = p_only_cycle);
$$;

revoke all on function public._build_user_voucher_json(uuid, uuid, integer) from public, anon, authenticated;

-- Upgrade get_reward_summary to include membership sync, VIP-only catalog filtering,
-- and batch usage counters for Sisa Penggunaan in Detail Voucher.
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
    and rv.is_catalog_redeemable = true
    and (rv.requires_membership = false or v_has_membership = true);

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

-- Tighten redeem_reward_voucher to enforce redeemable + VIP exclusivity checks.
create or replace function public.redeem_reward_voucher(p_voucher_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_voucher public.reward_vouchers%rowtype;
  v_has_membership boolean := false;
  v_redeemed_count integer;
  v_balance integer;
  v_user_voucher_id uuid;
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

  select *
  into v_voucher
  from public.reward_vouchers
  where id = p_voucher_id
    and is_active = true
    and is_catalog_redeemable = true
    and valid_until >= current_date
  for share;

  if not found then
    raise exception 'Voucher unavailable or expired';
  end if;

  if v_voucher.requires_membership and not v_has_membership then
    raise exception 'Active Kedota Care VIP membership required';
  end if;

  perform pg_advisory_xact_lock(hashtext(v_uid::text));

  select count(*)::integer
  into v_redeemed_count
  from public.user_vouchers
  where user_id = v_uid
    and voucher_id = v_voucher.id
    and redeemed_points > 0;

  if v_redeemed_count >= v_voucher.total_quota then
    raise exception 'Voucher redemption quota reached';
  end if;

  select coalesce(sum(points_delta), 0)::integer
  into v_balance
  from public.reward_point_events
  where user_id = v_uid;

  if v_balance < v_voucher.points_cost then
    raise exception 'Insufficient points';
  end if;

  insert into public.user_vouchers (
    user_id, voucher_id, status, redeemed_points, source
  )
  values (
    v_uid, v_voucher.id, 'active', v_voucher.points_cost, 'reward'
  )
  returning id into v_user_voucher_id;

  insert into public.reward_point_events (
    user_id, event_type, reference_key, points_delta, description
  )
  values (
    v_uid,
    'voucher_redeemed',
    'redeem:' || v_user_voucher_id::text,
    -v_voucher.points_cost,
    'Redeemed ' || v_voucher.code
  );

  return jsonb_build_object(
    'user_voucher_id', v_user_voucher_id,
    'points_balance', v_balance - v_voucher.points_cost,
    'remaining_quota', greatest(v_voucher.total_quota - v_redeemed_count - 1, 0)
  );
end;
$$;

-- Public RPC: fetch Kedota Care VIP plan info, active subscription, live monthly
-- savings from appointments.discount_amount, and active monthly benefit vouchers.
create or replace function public.get_membership_summary()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_plan public.membership_plans%rowtype;
  v_mbr public.user_memberships%rowtype;
  v_has_active boolean := false;
  v_member_name text := 'Pasien Kedota';
  v_photo_url text;
  v_tax_amount integer;
  v_total_amount integer;
  v_saved_month integer := 0;
  v_progress integer := 0;
  v_month_start date := date_trunc('month', now() at time zone 'Asia/Jakarta')::date;
  v_benefits jsonb := '[]'::jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  perform public._sync_user_rewards(v_uid);
  perform public._sync_user_membership(v_uid);

  select *
  into v_plan
  from public.membership_plans
  where code = 'kedota_care_vip'
    and is_active = true
  limit 1;

  v_tax_amount := round(v_plan.price_amount * (v_plan.tax_percent::numeric / 100.0))::integer;
  v_total_amount := v_plan.price_amount + v_tax_amount;

  select
    coalesce(nullif(trim(full_name), ''), 'Pasien Kedota'),
    profile_photo_url
  into v_member_name, v_photo_url
  from public.profiles
  where id = v_uid
  limit 1;

  select *
  into v_mbr
  from public.user_memberships
  where user_id = v_uid
    and status = 'active'
    and valid_until >= current_date
  order by valid_until desc, created_at desc
  limit 1;

  v_has_active := found;

  select coalesce(sum(a.discount_amount), 0)::integer
  into v_saved_month
  from public.appointments a
  where a.booker_id = v_uid
    and (a.created_at at time zone 'Asia/Jakarta')::date >= v_month_start
    and coalesce(a.appointment_status, '') <> 'cancelled'
    and coalesce(a.payment_status, '') <> 'rejected';

  if v_plan.potential_monthly_savings > 0 then
    v_progress := least(
      greatest(round((v_saved_month::numeric / v_plan.potential_monthly_savings::numeric) * 100.0)::integer, 0),
      100
    );
  end if;

  if v_has_active then
    v_benefits := public._build_user_voucher_json(
      v_uid,
      v_mbr.id,
      v_mbr.last_synced_cycle
    );
  end if;

  return jsonb_build_object(
    'is_active', v_has_active,
    'member_name', coalesce(v_member_name, 'Pasien Kedota'),
    'profile_photo_url', v_photo_url,
    'saved_this_month', v_saved_month,
    'savings_progress_percent', v_progress,
    'plan', jsonb_build_object(
      'code', v_plan.code,
      'name', v_plan.name,
      'subtitle', v_plan.subtitle,
      'price_amount', v_plan.price_amount,
      'tax_percent', v_plan.tax_percent,
      'tax_amount', v_tax_amount,
      'total_amount', v_total_amount,
      'duration_days', v_plan.duration_days,
      'potential_monthly_savings', v_plan.potential_monthly_savings
    ),
    'active_membership', case
      when v_has_active then jsonb_build_object(
        'id', v_mbr.id,
        'plan_code', v_mbr.plan_code,
        'status', v_mbr.status,
        'payment_method', v_mbr.payment_method,
        'base_price', v_mbr.base_price,
        'tax_amount', v_mbr.tax_amount,
        'total_amount', v_mbr.total_amount,
        'starts_at', v_mbr.starts_at::text,
        'valid_until', v_mbr.valid_until::text,
        'current_cycle', v_mbr.last_synced_cycle
      )
      else null
    end,
    'benefits', v_benefits
  );
end;
$$;

-- Public RPC: purchase Kedota Care VIP and immediately issue Cycle 1 monthly benefits.
create or replace function public.purchase_kedota_membership(
  p_payment_method text,
  p_plan_code text default 'kedota_care_vip'
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_plan public.membership_plans%rowtype;
  v_tax_amount integer;
  v_total_amount integer;
  v_method text;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  v_method := lower(trim(coalesce(p_payment_method, 'qris')));
  if v_method = '' then
    v_method := 'qris';
  end if;

  select *
  into v_plan
  from public.membership_plans
  where code = coalesce(nullif(trim(p_plan_code), ''), 'kedota_care_vip')
    and is_active = true
  for share;

  if not found then
    raise exception 'Membership plan unavailable';
  end if;

  perform pg_advisory_xact_lock(hashtext(v_uid::text));

  update public.user_memberships
  set status = 'expired'
  where user_id = v_uid
    and status = 'active';

  v_tax_amount := round(v_plan.price_amount * (v_plan.tax_percent::numeric / 100.0))::integer;
  v_total_amount := v_plan.price_amount + v_tax_amount;

  insert into public.user_memberships (
    user_id,
    plan_code,
    status,
    payment_method,
    base_price,
    tax_amount,
    total_amount,
    starts_at,
    valid_until
  )
  values (
    v_uid,
    v_plan.code,
    'active',
    v_method,
    v_plan.price_amount,
    v_tax_amount,
    v_total_amount,
    current_date,
    current_date + v_plan.duration_days
  );

  perform public._sync_user_membership(v_uid);
  return public.get_membership_summary();
end;
$$;

grant execute on function public.get_membership_summary() to authenticated;
grant execute on function public.purchase_kedota_membership(text, text) to authenticated;
