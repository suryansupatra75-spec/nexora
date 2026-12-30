-- Add missing profile fields so all Edit Profile data persists across re-login.
alter table public.profiles
  add column if not exists handle text not null default ''
    check (char_length(handle) <= 32),
  add column if not exists availability_tag text not null default ''
    check (char_length(availability_tag) <= 40),
  add column if not exists skills text[] not null default '{}',
  add column if not exists wanted_skills text[] not null default '{}';

-- Create profile-media Storage bucket for HD avatars & covers (max 5 MB).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'profile-media',
  'profile-media',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = true,
  file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- Strict folder-scoped RLS policies for profile-media:
-- Public read for verified HTTPS URLs; write/update/delete strictly own folder.
drop policy if exists "profile_media_public_read" on storage.objects;
create policy "profile_media_public_read"
  on storage.objects for select
  to public
  using (bucket_id = 'profile-media');

drop policy if exists "profile_media_auth_insert" on storage.objects;
create policy "profile_media_auth_insert"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'profile-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "profile_media_auth_update" on storage.objects;
create policy "profile_media_auth_update"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'profile-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  )
  with check (
    bucket_id = 'profile-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "profile_media_auth_delete" on storage.objects;
create policy "profile_media_auth_delete"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'profile-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
