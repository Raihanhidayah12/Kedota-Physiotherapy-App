-- Real referral code validator against registered Kedota patient medical codes.
create or replace function public.validate_booking_referral(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_clean text := upper(trim(coalesce(p_code, '')));
  v_owner_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if v_clean = '' then
    return jsonb_build_object(
      'valid', false,
      'reason', 'empty'
    );
  end if;

  select p.id
  into v_owner_id
  from public.profiles p
  where upper(trim(coalesce(p.medical_code, ''))) = v_clean
  limit 1;

  if not found then
    return jsonb_build_object(
      'valid', false,
      'reason', 'not_found'
    );
  end if;

  if v_owner_id = v_uid then
    return jsonb_build_object(
      'valid', false,
      'reason', 'own_code'
    );
  end if;

  return jsonb_build_object(
    'valid', true,
    'code', v_clean,
    'discount_percent', 10,
    'max_discount_amount', 50000
  );
end;
$$;

grant execute on function public.validate_booking_referral(text) to authenticated;
