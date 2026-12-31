-- Team Finder. Table access stays private. The board exposes only filled
-- role names to bystanders, never pitches or the applicant roster.
create table public.teams (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 70),
  brief text not null check (char_length(btrim(brief)) between 10 and 500),
  roles text[] not null check (cardinality(roles) between 1 and 8),
  created_at timestamptz not null default now()
);
create index teams_created on public.teams(created_at desc);
create index teams_owner on public.teams(owner_id);
create table public.team_applications (
  team_id uuid not null references public.teams(id) on delete cascade,
  applicant_id uuid not null references public.profiles(id) on delete cascade,
  role_name text not null,
  pitch text not null check (char_length(btrim(pitch)) between 3 and 300),
  status text not null default 'pending' check (status in ('pending','accepted','declined')),
  primary key (team_id, applicant_id)
);
create index team_applicants on public.team_applications(applicant_id);
create unique index team_role_taken on public.team_applications(team_id,role_name)
where status = 'accepted';
alter table public.teams enable row level security;
alter table public.team_applications enable row level security;
revoke all on public.teams, public.team_applications from public, anon, authenticated;

create function public.team_action(
  p_action text, p_team uuid default null, p_person uuid default null,
  p_title text default null, p_body text default null, p_roles text[] default null,
  p_role text default null
) returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  team public.teams%rowtype;
  selected_role text;
begin
  if me is null then raise exception 'Sign in required'; end if;
  if p_action = 'create' then
    if cardinality(p_roles) not between 1 and 8 or array_ndims(p_roles) <> 1
      or exists (select 1 from unnest(p_roles) r where r is null or char_length(btrim(r)) not between 2 and 36)
      or (select count(distinct lower(btrim(r))) from unnest(p_roles) r) <> cardinality(p_roles)
    then raise exception 'Invalid roles'; end if;
    insert into public.teams(owner_id,title,brief,roles)
    values (me,btrim(p_title),btrim(p_body),array(select btrim(r) from unnest(p_roles) r));
    return;
  end if;
  -- Serialize decisions and applications to prevent racing a newly filled role.
  select * into team from public.teams where id = p_team for update;
  if not found then raise exception 'Listing unavailable'; end if;
  if p_action = 'withdraw' then
    delete from public.team_applications where team_id = p_team and applicant_id = me;
  elsif p_action = 'apply' and me <> team.owner_id and not public.is_blocked(me,team.owner_id)
      and p_role = any(team.roles) and not exists (
        select 1 from public.team_applications where team_id = p_team
        and role_name = p_role and status = 'accepted'
      ) then
    insert into public.team_applications(team_id,applicant_id,role_name,pitch)
    values (p_team,me,p_role,btrim(p_body));
  elsif me = team.owner_id and p_action = 'close' then
    delete from public.teams where id = p_team;
  elsif me = team.owner_id and p_action in ('accept','decline')
      and not public.is_blocked(me,p_person) then
    update public.team_applications
    set status = case when p_action = 'accept' then 'accepted' else 'declined' end
    where team_id = p_team and applicant_id = p_person and status = 'pending'
    returning role_name into selected_role;
    if not found then raise exception 'Application unavailable'; end if;
    if p_action = 'accept' then
      update public.team_applications set status = 'declined'
      where team_id = p_team and role_name = selected_role and status = 'pending';
    end if;
  else
    raise exception 'Action unavailable';
  end if;
end;
$$;

create function public.team_board(p_offset integer default 0)
returns setof jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', t.id, 'owner', t.owner_id, 'name', p.display_name,
    'title', t.title, 'brief', t.brief, 'roles', t.roles,
    'filled', array(select a.role_name from public.team_applications a
      where a.team_id = t.id and a.status = 'accepted'),
    'applications', array(
      select jsonb_build_object('person', a.applicant_id, 'name', m.display_name,
        'role', a.role_name, 'pitch', a.pitch, 'status', a.status)
      from public.team_applications a join public.profiles m on m.id = a.applicant_id
      where a.team_id = t.id and (auth.uid() = t.owner_id or a.applicant_id = auth.uid())
        and not public.is_blocked(t.owner_id,a.applicant_id)
      order by a.status = 'pending' desc, a.applicant_id
    )
  )
  from public.teams t join public.profiles p on p.id = t.owner_id
  where auth.uid() is not null and not public.is_blocked(auth.uid(),t.owner_id)
  order by (t.owner_id = auth.uid() or exists (
    select 1 from public.team_applications a where a.team_id = t.id and a.applicant_id = auth.uid()
  )) desc, t.created_at desc, t.id
  limit 40 offset greatest(0,p_offset)
$$;
revoke all on function public.team_action(text,uuid,uuid,text,text,text[],text), public.team_board(integer) from public, anon;
grant execute on function public.team_action(text,uuid,uuid,text,text,text[],text), public.team_board(integer) to authenticated;
