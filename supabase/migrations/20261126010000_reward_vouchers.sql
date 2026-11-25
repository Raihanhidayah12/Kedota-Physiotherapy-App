-- Real database schema for Kedota Reward, Vouchers, and Loyalty Points.
-- Client roles only read catalog/own rows; all point & voucher mutations
-- run exclusively inside security-definer RPCs.

create table if not exists public.reward_vouchers (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  category text not null,
  discount_percent integer not null,
  max_discount_amount integer not null,
  min_therapy_count integer not null default 1,
  points_cost integer not null,
  total_quota integer not null default 3,
  valid_until date not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint reward_vouchers_category_check
    check (category in ('therapy', 'shipping', 'membership')),
  constraint reward_vouchers_discount_check
    check (discount_percent between 1 and 100),
  constraint reward_vouchers_max_discount_check
    check (max_discount_amount >= 0),
  constraint reward_vouchers_min_therapy_check
    check (min_therapy_count >= 1),
  constraint reward_vouchers_points_cost_check
    check (points_cost > 0),
  constraint reward_vouchers_total_quota_check
    check (total_quota >= 0)
);

create table if not exists public.user_vouchers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  voucher_id uuid not null references public.reward_vouchers (id) on delete cascade,
  status text not null default 'active',
  redeemed_points integer not null default 0,
  used_appointment_id uuid references public.appointments (id) on delete set null,
  redeemed_at timestamptz not null default now(),
  used_at timestamptz,
  constraint user_vouchers_status_check
    check (status in ('active', 'used', 'expired')),
  constraint user_vouchers_redeemed_points_check
    check (redeemed_points >= 0)
);

create table if not exists public.reward_point_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  event_type text not null,
  reference_key text not null,
  points_delta integer not null,
  description text,
  created_at timestamptz not null default now(),
  constraint reward_point_events_type_check
    check (
      event_type in (
        'welcome_bonus',
        'session_completed',
        'daily_task',
        'voucher_redeemed',
        'adjustment'
      )
    ),
  constraint reward_point_events_user_ref_unique unique (user_id, reference_key)
);

create index if not exists reward_vouchers_active_cat_idx
  on public.reward_vouchers (is_active, category, points_cost);

create index if not exists user_vouchers_user_status_idx
  on public.user_vouchers (user_id, status, redeemed_at desc);

create index if not exists user_vouchers_user_voucher_idx
  on public.user_vouchers (user_id, voucher_id);

create index if not exists reward_point_events_user_created_idx
  on public.reward_point_events (user_id, created_at desc);

alter table public.reward_vouchers enable row level security;
alter table public.user_vouchers enable row level security;
alter table public.reward_point_events enable row level security;

drop policy if exists reward_vouchers_select_active on public.reward_vouchers;
create policy reward_vouchers_select_active on public.reward_vouchers
for select to authenticated
using (is_active = true);

drop policy if exists user_vouchers_select_own on public.user_vouchers;
create policy user_vouchers_select_own on public.user_vouchers
for select to authenticated
using (user_id = (select auth.uid()));

drop policy if exists reward_point_events_select_own on public.reward_point_events;
create policy reward_point_events_select_own on public.reward_point_events
for select to authenticated
using (user_id = (select auth.uid()));

revoke all on public.reward_vouchers, public.user_vouchers, public.reward_point_events
  from anon, authenticated;
grant select on public.reward_vouchers, public.user_vouchers, public.reward_point_events
  to authenticated;
grant all on public.reward_vouchers, public.user_vouchers, public.reward_point_events
  to service_role;

-- Seed initial active voucher catalog matching Kedota Reward tiers.
insert into public.reward_vouchers (
  code,
  category,
  discount_percent,
  max_discount_amount,
  min_therapy_count,
  points_cost,
  total_quota,
  valid_until,
  is_active
)
values
  ('KDTV15', 'therapy', 15, 50000, 1, 100, 3, date '2026-12-31', true),
  ('KDTV20', 'therapy', 20, 75000, 3, 150, 2, date '2027-01-31', true),
  ('KDTV25', 'therapy', 25, 100000, 6, 250, 3, date '2027-02-28', true),
  ('KDTONGKIR', 'shipping', 100, 40000, 1, 80, 3, date '2026-12-31', true),
  ('KDTHALF', 'shipping', 50, 25000, 1, 50, 5, date '2027-01-31', true),
  ('KDTMBR50', 'membership', 50, 75000, 1, 150, 2, date '2027-02-28', true),
  ('KDTVIP20', 'membership', 20, 70000, 3, 200, 2, date '2027-02-28', true)
on conflict (code) do update
set
  category = excluded.category,
  discount_percent = excluded.discount_percent,
  max_discount_amount = excluded.max_discount_amount,
  min_therapy_count = excluded.min_therapy_count,
  points_cost = excluded.points_cost,
  total_quota = excluded.total_quota,
  valid_until = excluded.valid_until,
  is_active = excluded.is_active;

-- Internal helper: idempotently sync earned welcome + completed session points
-- and expire any past-due user vouchers for a given user.
create or replace function public._sync_user_rewards(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_starter_code text;
  v_voucher_id uuid;
begin
  if p_user_id is null then
    return;
  end if;

  -- 1. Ensure idempotent welcome bonus (150 points).
  insert into public.reward_point_events (
    user_id, event_type, reference_key, points_delta, description
  )
  values (
    p_user_id, 'welcome_bonus', 'welcome', 150, 'Welcome Loyalty Bonus'
  )
  on conflict (user_id, reference_key) do nothing;

  -- 2. Grant starter active vouchers once if not yet granted.
  for v_starter_code in select unnest(array['KDTV15', 'KDTONGKIR']) loop
    select id into v_voucher_id
    from public.reward_vouchers
    where code = v_starter_code and is_active = true and valid_until >= current_date
    limit 1;

    if v_voucher_id is not null and not exists (
      select 1
      from public.reward_point_events
      where user_id = p_user_id and reference_key = 'starter:' || v_starter_code
    ) then
      insert into public.reward_point_events (
        user_id, event_type, reference_key, points_delta, description
      )
      values (
        p_user_id,
        'adjustment',
        'starter:' || v_starter_code,
        0,
        'Starter voucher ' || v_starter_code
      );
      insert into public.user_vouchers (
        user_id, voucher_id, status, redeemed_points
      )
      values (
        p_user_id, v_voucher_id, 'active', 0
      );
    end if;
  end loop;

  -- 3. Credit +50 points for every completed physiotherapy appointment.
  insert into public.reward_point_events (
    user_id, event_type, reference_key, points_delta, description
  )
  select
    p_user_id,
    'session_completed',
    'appt:' || a.id::text,
    50,
    'Completed session ' || coalesce(a.booking_code, a.id::text)
  from public.appointments a
  where a.booker_id = p_user_id
    and a.appointment_status = 'completed'
  on conflict (user_id, reference_key) do nothing;

  -- 4. Automatically expire active user vouchers past valid_until.
  update public.user_vouchers uv
  set status = 'expired'
  from public.reward_vouchers rv
  where uv.voucher_id = rv.id
    and uv.user_id = p_user_id
    and uv.status = 'active'
    and rv.valid_until < current_date;
end;
$$;

revoke all on function public._sync_user_rewards(uuid) from public, anon, authenticated;

-- Public RPC: fetch synced balance, tier, catalog with live stock, and owned vouchers.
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
  v_catalog jsonb;
  v_owned jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  perform public._sync_user_rewards(v_uid);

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
    and rv.valid_until >= current_date;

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
        'points_cost', rv.points_cost,
        'valid_until', rv.valid_until::text,
        'status', uv.status,
        'redeemed_at', uv.redeemed_at
      )
      order by uv.redeemed_at desc
    ),
    '[]'::jsonb
  )
  into v_owned
  from public.user_vouchers uv
  join public.reward_vouchers rv on rv.id = uv.voucher_id
  where uv.user_id = v_uid
    and uv.status = 'active'
    and rv.valid_until >= current_date;

  return jsonb_build_object(
    'points_balance', v_points,
    'completed_sessions', v_completed,
    'tier', v_tier,
    'next_tier', v_next_tier,
    'sessions_to_next_tier', v_needed,
    'tier_valid_until', '2027-01-10',
    'catalog', v_catalog,
    'owned_vouchers', v_owned
  );
end;
$$;

-- Public RPC: sync daily independent task completion (+10 pts per checked task today).
create or replace function public.sync_daily_task_points(
  p_task_index integer,
  p_completed boolean
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_today text := to_char(now() at time zone 'Asia/Jakarta', 'YYYY-MM-DD');
  v_ref text;
  v_balance integer;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if p_task_index < 0 or p_task_index > 10 then
    raise exception 'Invalid task index';
  end if;

  perform public._sync_user_rewards(v_uid);
  v_ref := 'task:' || v_today || ':' || p_task_index::text;

  if p_completed then
    insert into public.reward_point_events (
      user_id, event_type, reference_key, points_delta, description
    )
    values (
      v_uid, 'daily_task', v_ref, 10, 'Daily independent exercise completed'
    )
    on conflict (user_id, reference_key) do nothing;
  else
    delete from public.reward_point_events
    where user_id = v_uid
      and reference_key = v_ref
      and event_type = 'daily_task';
  end if;

  select greatest(coalesce(sum(points_delta), 0), 0)::integer
  into v_balance
  from public.reward_point_events
  where user_id = v_uid;

  return v_balance;
end;
$$;

-- Public RPC: atomically redeem a voucher using points balance.
create or replace function public.redeem_reward_voucher(p_voucher_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_voucher public.reward_vouchers%rowtype;
  v_redeemed_count integer;
  v_balance integer;
  v_user_voucher_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  perform public._sync_user_rewards(v_uid);

  select *
  into v_voucher
  from public.reward_vouchers
  where id = p_voucher_id
    and is_active = true
    and valid_until >= current_date
  for share;

  if not found then
    raise exception 'Voucher unavailable or expired';
  end if;

  -- Serialize per-user point & quota checks using advisory lock keyed on user uuid.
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
    user_id, voucher_id, status, redeemed_points
  )
  values (
    v_uid, v_voucher.id, 'active', v_voucher.points_cost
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

-- Public RPC: mark an owned active voucher as used when creating an appointment.
create or replace function public.consume_user_voucher_for_appointment(
  p_user_voucher_id uuid,
  p_appointment_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_appt_owner uuid;
  v_updated integer;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select booker_id into v_appt_owner
  from public.appointments
  where id = p_appointment_id;

  if v_appt_owner is distinct from v_uid then
    raise exception 'Invalid appointment ownership';
  end if;

  update public.user_vouchers uv
  set
    status = 'used',
    used_appointment_id = p_appointment_id,
    used_at = now()
  from public.reward_vouchers rv
  where uv.id = p_user_voucher_id
    and uv.voucher_id = rv.id
    and uv.user_id = v_uid
    and uv.status = 'active'
    and rv.valid_until >= current_date;

  get diagnostics v_updated = row_count;
  return v_updated > 0;
end;
$$;

grant execute on function public.get_reward_summary() to authenticated;
grant execute on function public.sync_daily_task_points(integer, boolean) to authenticated;
grant execute on function public.redeem_reward_voucher(uuid) to authenticated;
grant execute on function public.consume_user_voucher_for_appointment(uuid, uuid) to authenticated;
