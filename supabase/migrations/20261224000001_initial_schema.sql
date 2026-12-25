-- NEXORA Initial Schema & Strict Row Level Security (Phase 2)
-- Privacy invariants:
--   1. Every table has RLS enabled.
--   2. Discovery is OFF by default (discovery_enabled = false).
--   3. Cross-user BLE token lookup is NOT granted to clients; use Edge Functions.
--   4. Messaging requires an accepted connection AND no block in either direction.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Helper trigger: keep updated_at current
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1. profiles
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  headline text not null default '' check (char_length(headline) <= 120),
  bio text not null default '' check (char_length(bio) <= 400),
  avatar_url text check (avatar_url is null or (char_length(avatar_url) <= 500 and avatar_url ~ '^https://')),
  interests text[] not null default '{}',
  networking_goals text[] not null default '{}',
  -- Privacy defaults (Rule 8: discovery OFF by default)
  discovery_enabled boolean not null default false,
  show_approx_presence boolean not null default true,
  auto_pause_hours smallint not null default 1 check (auto_pause_hours between 1 and 12),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Auto-create a profile row on signup with privacy-safe defaults
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, discovery_enabled)
  values (
    new.id,
    left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), 'NEXORA Member'), 80),
    false
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 2. blocks & reports
-- ---------------------------------------------------------------------------
create table if not exists public.blocks (
  id uuid primary key default gen_random_uuid(),
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  check (blocker_id <> blocked_id),
  unique (blocker_id, blocked_id)
);

create index if not exists idx_blocks_blocker on public.blocks(blocker_id);
create index if not exists idx_blocks_blocked on public.blocks(blocked_id);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reported_user_id uuid references public.profiles(id) on delete set null,
  reason text not null check (char_length(trim(reason)) between 2 and 80),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'open' check (status in ('open', 'reviewing', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  check (reported_user_id is null or reporter_id <> reported_user_id)
);

create index if not exists idx_reports_reporter on public.reports(reporter_id);

-- ---------------------------------------------------------------------------
-- 3. connections
-- ---------------------------------------------------------------------------
create table if not exists public.connections (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (requester_id <> addressee_id)
);

-- Enforce a single row per unordered user pair
create unique index if not exists idx_connections_unique_pair
  on public.connections (least(requester_id, addressee_id), greatest(requester_id, addressee_id));

create index if not exists idx_connections_requester on public.connections(requester_id);
create index if not exists idx_connections_addressee on public.connections(addressee_id);

drop trigger if exists trg_connections_updated_at on public.connections;
create trigger trg_connections_updated_at
  before update on public.connections
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Security helper functions
-- ---------------------------------------------------------------------------
create or replace function public.is_blocked(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    case
      when coalesce(auth.role(), '') <> 'service_role'
           and a is distinct from auth.uid()
           and b is distinct from auth.uid()
        then false
      else exists (
        select 1 from public.blocks
        where (blocker_id = a and blocked_id = b)
           or (blocker_id = b and blocked_id = a)
      )
    end;
$$;

create or replace function public.are_connected(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    case
      when coalesce(auth.role(), '') <> 'service_role'
           and a is distinct from auth.uid()
           and b is distinct from auth.uid()
        then false
      else exists (
        select 1 from public.connections
        where status = 'accepted'
          and ((requester_id = a and addressee_id = b)
            or (requester_id = b and addressee_id = a))
      )
    end;
$$;

revoke execute on function public.is_blocked(uuid, uuid) from public, anon;
grant execute on function public.is_blocked(uuid, uuid) to authenticated;

revoke execute on function public.are_connected(uuid, uuid) from public, anon;
grant execute on function public.are_connected(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. skills & user_skills
-- ---------------------------------------------------------------------------
create table if not exists public.skills (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(trim(name)) between 1 and 60),
  category text not null default 'General' check (char_length(category) <= 40),
  created_at timestamptz not null default now()
);

create table if not exists public.user_skills (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  skill_id uuid not null references public.skills(id) on delete cascade,
  kind text not null check (kind in ('teach', 'learn')),
  created_at timestamptz not null default now(),
  unique (user_id, skill_id, kind)
);

create index if not exists idx_user_skills_user on public.user_skills(user_id);
create index if not exists idx_user_skills_skill_kind on public.user_skills(skill_id, kind);

-- ---------------------------------------------------------------------------
-- 5. ble_ephemeral_tokens (owner-only RLS; Edge Function resolves nearby IDs)
-- ---------------------------------------------------------------------------
create table if not exists public.ble_ephemeral_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null unique check (char_length(token) between 16 and 64),
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_ble_tokens_user on public.ble_ephemeral_tokens(user_id);
create index if not exists idx_ble_tokens_expiry on public.ble_ephemeral_tokens(expires_at);

-- ---------------------------------------------------------------------------
-- 6. messages
-- ---------------------------------------------------------------------------
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 2000),
  read_at timestamptz,
  created_at timestamptz not null default now(),
  check (sender_id <> recipient_id)
);

create index if not exists idx_messages_pair_time
  on public.messages (least(sender_id, recipient_id), greatest(sender_id, recipient_id), created_at desc);

create index if not exists idx_messages_recipient_time
  on public.messages (recipient_id, created_at desc);

-- ---------------------------------------------------------------------------
-- 7. opportunities & opportunity_interests
-- ---------------------------------------------------------------------------
create table if not exists public.opportunities (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('need', 'offer')),
  category text not null check (char_length(trim(category)) between 1 and 40),
  title text not null check (char_length(trim(title)) between 3 and 120),
  description text not null check (char_length(trim(description)) between 10 and 2000),
  tags text[] not null default '{}',
  visible_nearby boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_opportunities_kind_active on public.opportunities(kind, is_active, created_at desc);
create index if not exists idx_opportunities_author on public.opportunities(author_id);

drop trigger if exists trg_opportunities_updated_at on public.opportunities;
create trigger trg_opportunities_updated_at
  before update on public.opportunities
  for each row execute function public.set_updated_at();

create table if not exists public.opportunity_interests (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now(),
  unique (opportunity_id, user_id)
);

create index if not exists idx_opportunity_interests_user
  on public.opportunity_interests(user_id);

-- ---------------------------------------------------------------------------
-- 8. skill_exchange_requests
-- ---------------------------------------------------------------------------
create table if not exists public.skill_exchange_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  offered_skill_id uuid not null references public.skills(id) on delete restrict,
  wanted_skill_id uuid not null references public.skills(id) on delete restrict,
  message text not null default '' check (char_length(message) <= 500),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected', 'cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (requester_id <> recipient_id)
);

create index if not exists idx_skill_exchange_requester
  on public.skill_exchange_requests(requester_id);
create index if not exists idx_skill_exchange_recipient
  on public.skill_exchange_requests(recipient_id);

drop trigger if exists trg_skill_exchange_updated_at on public.skill_exchange_requests;
create trigger trg_skill_exchange_updated_at
  before update on public.skill_exchange_requests
  for each row execute function public.set_updated_at();

-- ===========================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ===========================================================================
alter table public.profiles enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;
alter table public.connections enable row level security;
alter table public.skills enable row level security;
alter table public.user_skills enable row level security;
alter table public.ble_ephemeral_tokens enable row level security;
alter table public.messages enable row level security;
alter table public.opportunities enable row level security;
alter table public.opportunity_interests enable row level security;
alter table public.skill_exchange_requests enable row level security;

-- ---------------------------------------------------------------------------
-- Column-level UPDATE privileges & immutability triggers
-- ---------------------------------------------------------------------------
create or replace function public.enforce_connections_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    if new.id is distinct from old.id
       or new.requester_id is distinct from old.requester_id
       or new.addressee_id is distinct from old.addressee_id
       or new.created_at is distinct from old.created_at then
      raise exception 'Only status may be updated on connections';
    end if;

    if new.status = 'accepted' and public.is_blocked(old.requester_id, old.addressee_id) then
      raise exception 'Cannot accept connection while a block exists';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_connections_enforce_update on public.connections;
create trigger trg_connections_enforce_update
  before update on public.connections
  for each row execute function public.enforce_connections_update();

create or replace function public.enforce_messages_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    if new.id is distinct from old.id
       or new.sender_id is distinct from old.sender_id
       or new.recipient_id is distinct from old.recipient_id
       or new.body is distinct from old.body
       or new.created_at is distinct from old.created_at then
      raise exception 'Only read_at may be updated on messages';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_messages_enforce_update on public.messages;
create trigger trg_messages_enforce_update
  before update on public.messages
  for each row execute function public.enforce_messages_update();

create or replace function public.enforce_skill_exchange_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    if new.id is distinct from old.id
       or new.requester_id is distinct from old.requester_id
       or new.recipient_id is distinct from old.recipient_id
       or new.offered_skill_id is distinct from old.offered_skill_id
       or new.wanted_skill_id is distinct from old.wanted_skill_id
       or new.message is distinct from old.message
       or new.created_at is distinct from old.created_at then
      raise exception 'Only status may be updated on skill_exchange_requests';
    end if;

    if old.status <> 'pending' then
      raise exception 'Only pending skill exchange requests can be updated';
    end if;

    if auth.uid() = old.recipient_id then
      if new.status not in ('accepted', 'rejected') then
        raise exception 'Recipient may only accept or reject a skill exchange request';
      end if;
      if new.status = 'accepted' and public.is_blocked(old.requester_id, old.recipient_id) then
        raise exception 'Cannot accept skill exchange request while a block exists';
      end if;
    elsif auth.uid() = old.requester_id then
      if new.status <> 'cancelled' then
        raise exception 'Requester may only cancel a skill exchange request';
      end if;
    else
      raise exception 'Not authorized to update this skill exchange request';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_skill_exchange_enforce_update on public.skill_exchange_requests;
create trigger trg_skill_exchange_enforce_update
  before update on public.skill_exchange_requests
  for each row execute function public.enforce_skill_exchange_update();

revoke update on public.connections from authenticated;
grant update (status) on public.connections to authenticated;

revoke update on public.messages from authenticated;
grant update (read_at) on public.messages to authenticated;

revoke update on public.skill_exchange_requests from authenticated;
grant update (status) on public.skill_exchange_requests to authenticated;

-- BLE ephemeral tokens are issued strictly server-side via Edge Function (service_role)
revoke insert on public.ble_ephemeral_tokens from authenticated;

-- profiles
create policy "profiles_select_visible"
  on public.profiles for select
  to authenticated
  using (
    id = auth.uid()
    or (
      (discovery_enabled = true or public.are_connected(auth.uid(), id))
      and not public.is_blocked(auth.uid(), id)
    )
  );

create policy "profiles_insert_own"
  on public.profiles for insert
  to authenticated
  with check (id = auth.uid());

create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- blocks
create policy "blocks_select_own"
  on public.blocks for select
  to authenticated
  using (blocker_id = auth.uid());

create policy "blocks_insert_own"
  on public.blocks for insert
  to authenticated
  with check (blocker_id = auth.uid() and blocked_id <> auth.uid());

create policy "blocks_delete_own"
  on public.blocks for delete
  to authenticated
  using (blocker_id = auth.uid());

-- reports
create policy "reports_select_own"
  on public.reports for select
  to authenticated
  using (reporter_id = auth.uid());

create policy "reports_insert_own"
  on public.reports for insert
  to authenticated
  with check (
    reporter_id = auth.uid()
    and reported_user_id <> auth.uid()
    and status = 'open'
  );

-- connections
create policy "connections_select_participants"
  on public.connections for select
  to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid());

create policy "connections_insert_requester"
  on public.connections for insert
  to authenticated
  with check (
    requester_id = auth.uid()
    and addressee_id <> auth.uid()
    and status = 'pending'
    and not public.is_blocked(auth.uid(), addressee_id)
  );

create policy "connections_update_addressee"
  on public.connections for update
  to authenticated
  using (addressee_id = auth.uid() and status = 'pending')
  with check (
    addressee_id = auth.uid()
    and status in ('accepted', 'rejected')
    and (status <> 'accepted' or not public.is_blocked(auth.uid(), requester_id))
  );

create policy "connections_delete_participants"
  on public.connections for delete
  to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid());

-- skills (read-only catalog for authenticated users; managed server-side)
create policy "skills_select_authenticated"
  on public.skills for select
  to authenticated
  using (true);

-- user_skills
create policy "user_skills_select_visible"
  on public.user_skills for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      not public.is_blocked(auth.uid(), user_id)
      and (
        public.are_connected(auth.uid(), user_id)
        or exists (
          select 1 from public.profiles p
          where p.id = user_skills.user_id and p.discovery_enabled = true
        )
      )
    )
  );

create policy "user_skills_insert_own"
  on public.user_skills for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "user_skills_delete_own"
  on public.user_skills for delete
  to authenticated
  using (user_id = auth.uid());

-- ble_ephemeral_tokens (STRICTLY owner-only; issued via ble-ephemeral-token Edge Function)
create policy "ble_tokens_select_own"
  on public.ble_ephemeral_tokens for select
  to authenticated
  using (user_id = auth.uid());

-- Direct client INSERT intentionally disallowed: tokens are issued server-side
-- via the ble-ephemeral-token Edge Function using service_role.

create policy "ble_tokens_delete_own"
  on public.ble_ephemeral_tokens for delete
  to authenticated
  using (user_id = auth.uid());

-- messages (accepted connection AND no block in either direction)
create policy "messages_select_participants"
  on public.messages for select
  to authenticated
  using (sender_id = auth.uid() or recipient_id = auth.uid());

create policy "messages_insert_connected_only"
  on public.messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and public.are_connected(auth.uid(), recipient_id)
    and not public.is_blocked(auth.uid(), recipient_id)
  );

create policy "messages_update_read_receipt"
  on public.messages for update
  to authenticated
  using (recipient_id = auth.uid())
  with check (recipient_id = auth.uid());

-- opportunities
create policy "opportunities_select_visible"
  on public.opportunities for select
  to authenticated
  using (
    author_id = auth.uid()
    or (is_active = true and not public.is_blocked(auth.uid(), author_id))
  );

create policy "opportunities_insert_own"
  on public.opportunities for insert
  to authenticated
  with check (author_id = auth.uid());

create policy "opportunities_update_own"
  on public.opportunities for update
  to authenticated
  using (author_id = auth.uid())
  with check (author_id = auth.uid());

create policy "opportunities_delete_own"
  on public.opportunities for delete
  to authenticated
  using (author_id = auth.uid());

-- opportunity_interests
create policy "opportunity_interests_select_own_or_author"
  on public.opportunity_interests for select
  to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.opportunities o
      where o.id = opportunity_id and o.author_id = auth.uid()
    )
  );

create policy "opportunity_interests_insert_own"
  on public.opportunity_interests for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.opportunities o
      where o.id = opportunity_id
        and o.is_active = true
        and o.author_id <> auth.uid()
        and not public.is_blocked(auth.uid(), o.author_id)
    )
  );

create policy "opportunity_interests_delete_own"
  on public.opportunity_interests for delete
  to authenticated
  using (user_id = auth.uid());

-- skill_exchange_requests
create policy "skill_exchange_select_participants"
  on public.skill_exchange_requests for select
  to authenticated
  using (requester_id = auth.uid() or recipient_id = auth.uid());

create policy "skill_exchange_insert_requester"
  on public.skill_exchange_requests for insert
  to authenticated
  with check (
    requester_id = auth.uid()
    and recipient_id <> auth.uid()
    and status = 'pending'
    and not public.is_blocked(auth.uid(), recipient_id)
  );

create policy "skill_exchange_update_participants"
  on public.skill_exchange_requests for update
  to authenticated
  using (
    (recipient_id = auth.uid() and status = 'pending')
    or (requester_id = auth.uid() and status = 'pending')
  )
  with check (
    (recipient_id = auth.uid() and status in ('accepted', 'rejected'))
    or (requester_id = auth.uid() and status = 'cancelled')
  );
