-- NEXORA Level 2 MVP — Additive Schema Migration (Profiles, Media, Social Links,
-- Experience, Education, Projects, Notifications).
-- Preserves all existing tables, RLS policies, and canonical skills/user_skills.

-- ---------------------------------------------------------------------------
-- 1. Extend public.profiles with rich profile & granular visibility fields
-- ---------------------------------------------------------------------------
alter table public.profiles
  add column if not exists cover_url text
    check (cover_url is null or (char_length(cover_url) <= 500 and cover_url ~ '^https://')),
  add column if not exists role_label text not null default ''
    check (char_length(role_label) <= 80),
  add column if not exists status_label text not null default ''
    check (char_length(status_label) <= 40),
  add column if not exists experience_summary text not null default ''
    check (char_length(experience_summary) <= 400),
  add column if not exists is_public boolean not null default true,
  add column if not exists show_bio boolean not null default true,
  add column if not exists show_experience boolean not null default true,
  add column if not exists show_projects boolean not null default true,
  add column if not exists show_social_links boolean not null default true;

-- ---------------------------------------------------------------------------
-- 2. public.social_links (HTTPS-only, owner-controlled visibility)
-- ---------------------------------------------------------------------------
create table if not exists public.social_links (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in (
    'youtube', 'github', 'linkedin', 'instagram', 'portfolio', 'x', 'website'
  )),
  label text not null check (char_length(trim(label)) between 1 and 60),
  url text not null check (char_length(url) <= 500 and url ~ '^https://'),
  is_visible boolean not null default true,
  display_order smallint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_social_links_user on public.social_links(user_id, display_order);

drop trigger if exists trg_social_links_updated_at on public.social_links;
create trigger trg_social_links_updated_at
  before update on public.social_links
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 3. public.experiences
-- ---------------------------------------------------------------------------
create table if not exists public.experiences (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 100),
  organization text not null check (char_length(trim(organization)) between 1 and 100),
  description text not null default '' check (char_length(description) <= 600),
  start_date date,
  end_date date,
  is_current boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_date is null or start_date is null or end_date >= start_date)
);

create index if not exists idx_experiences_user on public.experiences(user_id);

drop trigger if exists trg_experiences_updated_at on public.experiences;
create trigger trg_experiences_updated_at
  before update on public.experiences
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 4. public.education
-- ---------------------------------------------------------------------------
create table if not exists public.education (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  institution text not null check (char_length(trim(institution)) between 1 and 120),
  program text not null default '' check (char_length(program) <= 120),
  description text not null default '' check (char_length(description) <= 500),
  start_year smallint check (start_year is null or start_year between 1950 and 2100),
  end_year smallint check (end_year is null or end_year between 1950 and 2100),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_year is null or start_year is null or end_year >= start_year)
);

create index if not exists idx_education_user on public.education(user_id);

drop trigger if exists trg_education_updated_at on public.education;
create trigger trg_education_updated_at
  before update on public.education
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 5. public.projects (public showcase only for non-owners)
-- ---------------------------------------------------------------------------
create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 100),
  description text not null default '' check (char_length(description) <= 800),
  image_url text check (image_url is null or (char_length(image_url) <= 500 and image_url ~ '^https://')),
  technologies text[] not null default '{}',
  role_label text not null default '' check (char_length(role_label) <= 60),
  project_url text check (project_url is null or (char_length(project_url) <= 500 and project_url ~ '^https://')),
  repo_url text check (repo_url is null or (char_length(repo_url) <= 500 and repo_url ~ '^https://')),
  is_public boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_projects_user on public.projects(user_id, is_public);

drop trigger if exists trg_projects_updated_at on public.projects;
create trigger trg_projects_updated_at
  before update on public.projects
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 6. public.notifications (owner-only read & read_at update)
-- ---------------------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check (category in (
    'connection_request', 'connection_accepted', 'message',
    'opportunity_interest', 'skill_exchange', 'account'
  )),
  title text not null check (char_length(trim(title)) between 1 and 120),
  body text not null default '' check (char_length(body) <= 300),
  target_type text,
  target_id uuid,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_time
  on public.notifications(user_id, created_at desc);

-- ===========================================================================
-- ROW LEVEL SECURITY (RLS) — Strict Least Privilege
-- ===========================================================================
alter table public.social_links enable row level security;
alter table public.experiences enable row level security;
alter table public.education enable row level security;
alter table public.projects enable row level security;
alter table public.notifications enable row level security;

-- Enforce is_public on profiles once the column exists
drop policy if exists "profiles_select_visible" on public.profiles;
create policy "profiles_select_visible"
  on public.profiles for select
  to authenticated
  using (
    id = auth.uid()
    or (
      ((discovery_enabled = true and is_public = true)
        or public.are_connected(auth.uid(), id))
      and not public.is_blocked(auth.uid(), id)
    )
  );

-- social_links: hidden links strictly owner-only
create policy "social_links_select_visible"
  on public.social_links for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      is_visible = true
      and not public.is_blocked(auth.uid(), user_id)
      and exists (
        select 1 from public.profiles p
        where p.id = user_id
          and p.show_social_links = true
          and ((p.discovery_enabled = true and p.is_public = true)
            or public.are_connected(auth.uid(), user_id))
      )
    )
  );

create policy "social_links_insert_own"
  on public.social_links for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "social_links_update_own"
  on public.social_links for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "social_links_delete_own"
  on public.social_links for delete
  to authenticated
  using (user_id = auth.uid());

-- experiences
create policy "experiences_select_visible"
  on public.experiences for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      not public.is_blocked(auth.uid(), user_id)
      and exists (
        select 1 from public.profiles p
        where p.id = user_id
          and p.show_experience = true
          and ((p.discovery_enabled = true and p.is_public = true)
            or public.are_connected(auth.uid(), user_id))
      )
    )
  );

create policy "experiences_insert_own"
  on public.experiences for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "experiences_update_own"
  on public.experiences for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "experiences_delete_own"
  on public.experiences for delete
  to authenticated
  using (user_id = auth.uid());

-- education
create policy "education_select_visible"
  on public.education for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      not public.is_blocked(auth.uid(), user_id)
      and exists (
        select 1 from public.profiles p
        where p.id = user_id
          and p.show_experience = true
          and ((p.discovery_enabled = true and p.is_public = true)
            or public.are_connected(auth.uid(), user_id))
      )
    )
  );

create policy "education_insert_own"
  on public.education for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "education_update_own"
  on public.education for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "education_delete_own"
  on public.education for delete
  to authenticated
  using (user_id = auth.uid());

-- projects: only is_public = true visible to non-owners
create policy "projects_select_visible"
  on public.projects for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      is_public = true
      and not public.is_blocked(auth.uid(), user_id)
      and exists (
        select 1 from public.profiles p
        where p.id = user_id
          and p.show_projects = true
          and ((p.discovery_enabled = true and p.is_public = true)
            or public.are_connected(auth.uid(), user_id))
      )
    )
  );

create policy "projects_insert_own"
  on public.projects for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "projects_update_own"
  on public.projects for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "projects_delete_own"
  on public.projects for delete
  to authenticated
  using (user_id = auth.uid());

-- notifications: strictly owner-only; inserts happen server-side via triggers/EF
create policy "notifications_select_own"
  on public.notifications for select
  to authenticated
  using (user_id = auth.uid());

revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;

create policy "notifications_update_read_own"
  on public.notifications for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Storage note (configure in Supabase Dashboard / CLI):
--   Bucket: profile-media (public read for verified URLs; authenticated write
--   restricted strictly to folder prefix `${auth.uid()}/`, max 5 MB,
--   allowed MIME: image/jpeg, image/png, image/webp).
--   Never store raw image bytes inside PostgreSQL table columns.
-- ---------------------------------------------------------------------------
