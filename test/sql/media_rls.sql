-- Local disposable Postgres only. Simulate the Supabase roles and storage schema.
\set ON_ERROR_STOP on
begin;
create role authenticated;
create role anon;
create role service_role;
create schema auth;
create schema storage;
create table auth.users (id uuid primary key, raw_user_meta_data jsonb);
create function auth.uid() returns uuid language sql stable as
$$ select current_setting('test.user_id', true)::uuid $$;
create function auth.role() returns text language sql stable as
$$ select current_user::text $$;
create table storage.buckets(id text primary key,name text, public boolean,
  file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects(bucket_id text, name text);
alter table storage.objects enable row level security;
create function storage.filename(text) returns text language sql immutable as
$$ select split_part($1,'/',-1) $$;
create function storage.foldername(text) returns text[] language sql immutable as
$$ select (string_to_array($1,'/'))[1:array_length(string_to_array($1,'/'),1)-1] $$;
grant usage on schema auth, storage to authenticated;
grant select,insert,delete on storage.objects to authenticated;
\i supabase/migrations/20261224000001_initial_schema.sql
\i supabase/migrations/20261224000002_level2_profiles.sql
\i supabase/migrations/20261230113800_profile_storage_and_fields.sql
\i supabase/migrations/20261231000001_profile_posts.sql
\i supabase/migrations/20261231130000_chat_files.sql
\i supabase/migrations/20261231182349_profile_frames_and_connection_levels.sql
\i supabase/migrations/20270101000001_teams.sql
grant select on public.profiles, public.messages to authenticated;
grant insert on public.messages to authenticated;
\set a '11111111-1111-4111-8111-111111111111'
\set b '22222222-2222-4222-8222-222222222222'
\set c '33333333-3333-4333-8333-333333333333'
insert into auth.users(id) values (:'a'),(:'b'),(:'c');
insert into public.connections(requester_id,addressee_id,status) values (:'a',:'b','accepted');
set local role authenticated;
set local test.user_id = :'a';
do $$ begin
  assert public.connection_total(auth.uid())=1, 'Incorrect owner level';
end $$;
insert into storage.objects values ('chat-files', :'a'||'/'||:'b'||'/'||gen_random_uuid()),
  ('profile-posts', :'a'||'/'||gen_random_uuid()||'.jpg');
insert into public.messages(sender_id,recipient_id,body) values (:'a',:'b','Hello');
do $$ begin assert (select count(*) from storage.objects)=2, 'Owner cannot see both files'; end $$;
set local test.user_id = :'b';
do $$ begin
  assert public.connection_total('11111111-1111-4111-8111-111111111111')=1, 'Peer badge missing';
  assert (select count(*) from storage.objects)=2,'Connected reader denied';
  assert (select count(*) from public.messages)=1,'Message missing';
  begin
    insert into storage.objects select bucket_id,name from storage.objects where bucket_id='chat-files';
    raise exception 'Sender spoof allowed';
  exception when insufficient_privilege then null; end;
end $$;
set local test.user_id = :'c';
do $$ begin
  assert public.connection_total('11111111-1111-4111-8111-111111111111') is null, 'Badge exposed to stranger';
  assert (select count(*) from storage.objects)=0, 'Stranger can see files';
  assert (select count(*) from public.messages)=0, 'Stranger can see messages';
end $$;
-- Team Finder. Only the host can decide, and applications are private.
set local test.user_id = :'a';
select public.team_action('create',p_title => 'Studio', p_body => 'Video editing suite', p_roles => array['Designer','Engineer']);
select (row_data->>'id')::uuid as room_key from public.team_board() row_data \gset
set local test.user_id = :'b';
select public.team_action('apply', :'room_key', p_body => 'My private pitch',p_role => 'Engineer');
set local test.user_id = :'c';
do $$ begin
  assert (select jsonb_array_length(t->'applications') from public.team_board() t) = 0,
    'Applicant details exposed to a third party';
  assert not has_table_privilege(current_user,'public.team_applications','SELECT'),
    'Direct access to proposals';
  begin
    perform public.team_action('accept',(select (t->>'id')::uuid from public.team_board() t),'22222222-2222-4222-8222-222222222222');
    raise exception 'Allowed third-party acceptance';
  exception when raise_exception then
    if sqlerrm <> 'Action unavailable' then raise; end if;
  end;
end $$;
select public.team_action('apply', :'room_key', p_body => 'A second pitch',p_role => 'Engineer');
set local test.user_id = :'a';
select public.team_action('accept', :'room_key', :'b');
set local test.user_id = :'c';
do $$ begin
  assert (select t #>> '{applications,0,status}' from public.team_board() t) = 'declined',
    'Competing application still pending';
  assert (select t #>> '{filled,0}' from public.team_board() t) = 'Engineer',
    'Accepted role missing';
end $$;
select public.team_action('withdraw', :'room_key');
reset role;
insert into public.blocks(blocker_id,blocked_id) values (:'a',:'b');
set local role authenticated;
set local test.user_id = :'b';
do $$ begin
  assert public.connection_total('11111111-1111-4111-8111-111111111111') is null, 'Badge exposed after block';
  assert public.connection_total(auth.uid())=0, 'Blocked peer counted';
  assert not exists (select from public.team_board()), 'Blocked team is visible';
  assert (select count(*) from storage.objects)=0, 'Block failed to revoke access';
end $$;
rollback;
