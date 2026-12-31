-- Private object keys are sender UUID / recipient UUID / random UUID.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-files','chat-files',false,5242880,array[
  'image/jpeg','image/png','image/webp','application/pdf','text/plain',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
]) on conflict (id) do update set public=false,
  file_size_limit=excluded.file_size_limit, allowed_mime_types=excluded.allowed_mime_types;

create or replace function public.chat_file_allowed(object_key text)
returns boolean language plpgsql stable security invoker set search_path = '' as $$
declare
  sender uuid;
  recipient uuid;
begin
  if array_length(string_to_array(object_key, '/'), 1) <> 3 then return false; end if;
  sender := split_part(object_key, '/', 1)::uuid;
  recipient := split_part(object_key, '/', 2)::uuid;
  return auth.uid() in (sender, recipient)
    and public.are_connected(sender, recipient)
    and not public.is_blocked(sender, recipient);
exception when invalid_text_representation then return false;
end;
$$;
revoke all on function public.chat_file_allowed(text) from public, anon;
grant execute on function public.chat_file_allowed(text) to authenticated;
drop policy if exists chat_files_upload on storage.objects;
create policy chat_files_upload on storage.objects for insert to authenticated
with check (bucket_id='chat-files' and split_part(name,'/',1)=auth.uid()::text
            and public.chat_file_allowed(name));
drop policy if exists chat_files_read on storage.objects;
create policy chat_files_read on storage.objects for select to authenticated
using (bucket_id='chat-files' and public.chat_file_allowed(name));
drop policy if exists chat_files_remove on storage.objects;
create policy chat_files_remove on storage.objects for delete to authenticated
using (bucket_id='chat-files' and split_part(name,'/',1)=auth.uid()::text);
