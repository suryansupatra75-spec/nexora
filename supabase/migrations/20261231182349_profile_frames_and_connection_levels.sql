-- Only the owner or an accepted, unblocked connection can see a total.
alter table public.profiles add column avatar_style text not null default 'plain'
  check (avatar_style in ('plain','fire','orbit','aurora','gold'));

create schema if not exists nexora_private;
revoke all on schema nexora_private from public, anon;
grant usage on schema nexora_private to authenticated;

-- The ordinary connections policy exposes only the caller's own rows.
-- Return an aggregate only, never names, ids, or an adjacency list.
create function nexora_private.connection_total(target uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select case when auth.uid() is not null and (
    target = auth.uid() or (
      public.are_connected(auth.uid(),target)
      and not public.is_blocked(auth.uid(),target)
      and exists (select 1 from public.profiles where id=target and is_public)
    )
  ) then (
    select count(*)::integer from public.connections c
    where c.status='accepted' and target in (c.requester_id,c.addressee_id)
    and not exists (
      select 1 from public.blocks b
      where (b.blocker_id=c.requester_id and b.blocked_id=c.addressee_id)
         or (b.blocker_id=c.addressee_id and b.blocked_id=c.requester_id)
    )
  ) end
$$;
revoke all on function nexora_private.connection_total(uuid) from public,anon;
grant execute on function nexora_private.connection_total(uuid) to authenticated;
create function public.connection_total(target uuid)
returns integer language sql stable security invoker set search_path = '' as $$
  select nexora_private.connection_total(target)
$$;
revoke all on function public.connection_total(uuid) from public,anon;
grant execute on function public.connection_total(uuid) to authenticated;
