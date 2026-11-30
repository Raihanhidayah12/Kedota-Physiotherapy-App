-- Harden RLS on public.profiles and public.appointments by removing broad public
-- SELECT policies and replacing pre-login / cross-user lookups with minimal,
-- least-privilege SECURITY DEFINER RPCs.

drop policy if exists "Allow public select on profiles" on public.profiles;
drop policy if exists "Users can read active appointment slots" on public.appointments;

revoke all on public.profiles, public.appointments from anon;

create or replace function public._normalize_id_phone_base(p_phone text)
returns text
language sql
immutable
as $$
  select case
    when regexp_replace(coalesce(p_phone, ''), '\D', '', 'g') like '62%'
      then substr(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), 3)
    when regexp_replace(coalesce(p_phone, ''), '\D', '', 'g') like '0%'
      then substr(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), 2)
    else regexp_replace(coalesce(p_phone, ''), '\D', '', 'g')
  end;
$$;

create or replace function public._mask_email(p_email text)
returns text
language plpgsql
immutable
as $$
declare
  v_clean text := trim(coalesce(p_email, ''));
  v_at integer;
  v_local text;
  v_domain text;
begin
  v_at := strpos(v_clean, '@');
  if v_at <= 1 then
    return null;
  end if;
  v_local := substr(v_clean, 1, v_at - 1);
  v_domain := substr(v_clean, v_at + 1);
  if length(v_local) <= 2 then
    return substr(v_local, 1, 1) || '*@' || v_domain;
  end if;
  return substr(v_local, 1, 1)
    || repeat('*', greatest(length(v_local) - 2, 1))
    || substr(v_local, length(v_local), 1)
    || '@'
    || v_domain;
end;
$$;

revoke all on function public._normalize_id_phone_base(text) from public, anon, authenticated;
revoke all on function public._mask_email(text) from public, anon, authenticated;

-- Pre-login / contact-uniqueness account status check without exposing profile PII.
create or replace function public.check_phone_account_status(p_phone text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_base text := public._normalize_id_phone_base(p_phone);
  v_profile public.profiles%rowtype;
  v_is_dormant boolean := false;
  v_last_seen timestamptz;
begin
  if v_base = '' then
    return jsonb_build_object('is_registered', false);
  end if;

  select p.*
  into v_profile
  from public.profiles p
  where public._normalize_id_phone_base(p.phone) = v_base
  order by (case when coalesce(trim(p.pin_hash), '') <> '' then 0 else 1 end), p.created_at desc
  limit 1;

  if not found then
    return jsonb_build_object('is_registered', false);
  end if;

  v_last_seen := coalesce(v_profile.last_login_at, v_profile.created_at);
  if coalesce(v_profile.status, '') in ('deactivated', 'recycled') then
    v_is_dormant := true;
  elsif v_last_seen is not null and v_last_seen <= (now() - interval '60 days') then
    v_is_dormant := true;
  end if;

  return jsonb_build_object(
    'is_registered', true,
    'is_own', (auth.uid() is not null and auth.uid() = v_profile.id),
    'is_dormant', v_is_dormant,
    'has_pin_hash', (coalesce(trim(v_profile.pin_hash), '') <> ''),
    'masked_email', case
      when v_is_dormant then public._mask_email(v_profile.email)
      else null
    end,
    'status', v_profile.status
  );
end;
$$;

grant execute on function public.check_phone_account_status(text) to anon, authenticated;

-- Check whether an email already belongs to another profile without returning any rows.
create or replace function public.is_email_registered(p_email text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select case
    when trim(coalesce(p_email, '')) = '' then false
    else exists (
      select 1
      from public.profiles p
      where lower(trim(coalesce(p.email, ''))) = lower(trim(p_email))
        and (auth.uid() is null or p.id <> auth.uid())
    )
  end;
$$;

grant execute on function public.is_email_registered(text) to anon, authenticated;

-- Check whether a candidate medical_code (KDT-...) is unused.
create or replace function public.is_medical_code_available(p_code text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select case
    when trim(coalesce(p_code, '')) = '' then false
    else not exists (
      select 1
      from public.profiles p
      where upper(trim(coalesce(p.medical_code, ''))) = upper(trim(p_code))
    )
  end;
$$;

grant execute on function public.is_medical_code_available(text) to anon, authenticated;

-- Verify PIN hash on the server and return auth email candidates ONLY when matched.
create or replace function public.resolve_login_auth_email(
  p_phone text,
  p_pin_hash text,
  p_legacy_pin_hash text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_base text := public._normalize_id_phone_base(p_phone);
  v_profile public.profiles%rowtype;
  v_stored text;
  v_matched boolean := false;
  v_emails text[] := array[]::text[];
begin
  if v_base <> '' then
    select p.*
    into v_profile
    from public.profiles p
    where public._normalize_id_phone_base(p.phone) = v_base
    order by (case when coalesce(trim(p.pin_hash), '') <> '' then 0 else 1 end), p.created_at desc
    limit 1;
  elsif auth.uid() is not null then
    select p.*
    into v_profile
    from public.profiles p
    where p.id = auth.uid()
    limit 1;
  end if;

  if not found then
    return jsonb_build_object(
      'found', false,
      'has_pin', false,
      'matched', false
    );
  end if;

  v_stored := coalesce(trim(v_profile.pin_hash), '');
  if v_stored = '' then
    return jsonb_build_object(
      'found', true,
      'has_pin', false,
      'matched', false
    );
  end if;

  v_matched := (v_stored = coalesce(trim(p_pin_hash), ''))
    or (coalesce(trim(p_legacy_pin_hash), '') <> '' and v_stored = trim(p_legacy_pin_hash));

  if not v_matched then
    return jsonb_build_object(
      'found', true,
      'has_pin', true,
      'matched', false
    );
  end if;

  if coalesce(trim(v_profile.auth_email), '') <> '' then
    v_emails := array_append(v_emails, trim(v_profile.auth_email));
  end if;
  if coalesce(trim(v_profile.email), '') <> ''
     and not (trim(v_profile.email) = any(v_emails)) then
    v_emails := array_append(v_emails, trim(v_profile.email));
  end if;

  return jsonb_build_object(
    'found', true,
    'has_pin', true,
    'matched', true,
    'profile_id', v_profile.id,
    'auth_emails', to_jsonb(v_emails)
  );
end;
$$;

grant execute on function public.resolve_login_auth_email(text, text, text) to anon, authenticated;

-- Verify birth date server-side for the Forgot PIN flow without reading birth_date on client.
create or replace function public.verify_profile_birth_date(
  p_phone text,
  p_birth_date date
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_base text := public._normalize_id_phone_base(p_phone);
  v_profile public.profiles%rowtype;
begin
  if p_birth_date is null or v_base = '' then
    return false;
  end if;

  select p.*
  into v_profile
  from public.profiles p
  where public._normalize_id_phone_base(p.phone) = v_base
  order by (case when coalesce(trim(p.pin_hash), '') <> '' then 0 else 1 end), p.created_at desc
  limit 1;

  if not found then
    return false;
  end if;

  if v_profile.birth_date is null then
    return false;
  end if;

  return v_profile.birth_date = p_birth_date;
end;
$$;

grant execute on function public.verify_profile_birth_date(text, date) to anon, authenticated;

-- Check if a candidate new PIN hash matches the stored pin_hash server-side.
create or replace function public.is_pin_same_as_stored(
  p_phone text,
  p_pin_hash text,
  p_legacy_pin_hash text default null
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_base text := public._normalize_id_phone_base(p_phone);
  v_stored text;
begin
  if v_base <> '' then
    select coalesce(trim(p.pin_hash), '')
    into v_stored
    from public.profiles p
    where public._normalize_id_phone_base(p.phone) = v_base
    order by (case when coalesce(trim(p.pin_hash), '') <> '' then 0 else 1 end), p.created_at desc
    limit 1;
  elsif auth.uid() is not null then
    select coalesce(trim(p.pin_hash), '')
    into v_stored
    from public.profiles p
    where p.id = auth.uid()
    limit 1;
  end if;

  if coalesce(v_stored, '') = '' then
    return false;
  end if;

  return v_stored = coalesce(trim(p_pin_hash), '')
    or (coalesce(trim(p_legacy_pin_hash), '') <> '' and v_stored = trim(p_legacy_pin_hash));
end;
$$;

grant execute on function public.is_pin_same_as_stored(text, text, text) to anon, authenticated;

-- Lookup profile matching caller's own Google OAuth email and sync email_verified.
create or replace function public.lookup_own_google_linked_profile()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_jwt_email text;
  v_profile public.profiles%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select nullif(trim(coalesce(u.email, '')), '')
  into v_jwt_email
  from auth.users u
  where u.id = v_uid;

  select p.*
  into v_profile
  from public.profiles p
  where p.id = v_uid
  limit 1;

  if not found and v_jwt_email is not null then
    select p.*
    into v_profile
    from public.profiles p
    where lower(trim(coalesce(p.email, ''))) = lower(v_jwt_email)
    order by p.created_at desc
    limit 1;
  end if;

  if not found then
    return jsonb_build_object('found', false);
  end if;

  if v_jwt_email is not null
     and lower(trim(coalesce(v_profile.email, ''))) = lower(v_jwt_email)
     and v_profile.email_verified is distinct from true then
    update public.profiles
    set email_verified = true
    where id = v_profile.id;
  end if;

  return jsonb_build_object(
    'found', true,
    'id', v_profile.id,
    'signup_method', v_profile.signup_method,
    'phone', v_profile.phone,
    'has_pin_hash', (coalesce(trim(v_profile.pin_hash), '') <> ''),
    'email', v_profile.email,
    'full_name', v_profile.full_name,
    'birth_date', v_profile.birth_date::text,
    'email_verified', true
  );
end;
$$;

revoke all on function public.lookup_own_google_linked_profile() from public, anon;
grant execute on function public.lookup_own_google_linked_profile() to authenticated;

-- Slot times booked across users (returns ONLY HH:MM slots, zero patient PII).
create or replace function public.get_booked_appointment_times(
  p_date date,
  p_service_type text,
  p_clinic_name text,
  p_exclude_appointment_id uuid default null
)
returns text[]
language plpgsql
security definer
set search_path = public
as $$
declare
  v_times text[];
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select coalesce(
    array_agg(distinct left(a.appointment_time::text, 5) order by left(a.appointment_time::text, 5)),
    array[]::text[]
  )
  into v_times
  from public.appointments a
  where a.appointment_date = p_date
    and a.service_type = p_service_type
    and coalesce(a.clinic_name, '') = coalesce(p_clinic_name, '')
    and a.appointment_status = 'upcoming'
    and (p_exclude_appointment_id is null or a.id <> p_exclude_appointment_id);

  return v_times;
end;
$$;

revoke all on function public.get_booked_appointment_times(date, text, text, uuid) from public, anon;
grant execute on function public.get_booked_appointment_times(date, text, text, uuid) to authenticated;

-- Boolean availability check for one slot (returns ONLY true/false).
create or replace function public.is_appointment_time_available(
  p_date date,
  p_time text,
  p_service_type text,
  p_clinic_name text,
  p_exclude_appointment_id uuid default null
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  return not exists (
    select 1
    from public.appointments a
    where a.appointment_date = p_date
      and left(a.appointment_time::text, 5) = left(trim(coalesce(p_time, '')), 5)
      and a.service_type = p_service_type
      and coalesce(a.clinic_name, '') = coalesce(p_clinic_name, '')
      and coalesce(a.appointment_status, '') <> 'cancelled'
      and (p_exclude_appointment_id is null or a.id <> p_exclude_appointment_id)
  );
end;
$$;

revoke all on function public.is_appointment_time_available(date, text, text, text, uuid) from public, anon;
grant execute on function public.is_appointment_time_available(date, text, text, text, uuid) to authenticated;
