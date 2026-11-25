-- Dedicated RPC to fetch synced non-zero point ledger events for Riwayat Poin UI.
create or replace function public.get_reward_point_history()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_events jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  perform public._sync_user_rewards(v_uid);

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', rpe.id,
        'event_type', rpe.event_type,
        'reference_key', rpe.reference_key,
        'points_delta', rpe.points_delta,
        'description', rpe.description,
        'created_at', rpe.created_at
      )
      order by rpe.created_at desc, rpe.id desc
    ),
    '[]'::jsonb
  )
  into v_events
  from public.reward_point_events rpe
  where rpe.user_id = v_uid
    and rpe.points_delta <> 0;

  return v_events;
end;
$$;

revoke all on function public.get_reward_point_history() from public, anon;
grant execute on function public.get_reward_point_history() to authenticated;
