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
reset role;
insert into public.blocks(blocker_id,blocked_id) values (:'a',:'b');
set local role authenticated;
set local test.user_id = :'b';
do $$ begin
  assert public.connection_total('11111111-1111-4111-8111-111111111111') is null, 'Badge exposed after block';
  assert public.connection_total(auth.uid())=0, 'Blocked peer counted';
  assert (select count(*) from storage.objects)=0, 'Block failed to revoke access';
end $$;
rollback;
