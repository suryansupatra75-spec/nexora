-- Photo posts are distinct from public avatars and app-private gallery files.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-posts', 'profile-posts', false, 8388608,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists profile_posts_read on storage.objects;
create policy profile_posts_read on storage.objects for select to authenticated
using (
  bucket_id = 'profile-posts'
  and (
    (storage.foldername(name))[1] = (select auth.uid()::text)
    or exists (
      select 1 from public.profiles p
      where p.id::text = (storage.foldername(storage.objects.name))[1]
        and p.is_public
        and public.are_connected(auth.uid(), p.id)
        and not public.is_blocked(auth.uid(), p.id)
    )
  )
);

drop policy if exists profile_posts_insert on storage.objects;
create policy profile_posts_insert on storage.objects for insert to authenticated
with check (
  bucket_id = 'profile-posts'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
  and storage.filename(name) ~ '^[0-9a-f-]{36}\.(jpg|png|webp)$'
  and array_length(storage.foldername(name), 1) = 1
);

drop policy if exists profile_posts_delete on storage.objects;
create policy profile_posts_delete on storage.objects for delete to authenticated
using (
  bucket_id = 'profile-posts'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
);
