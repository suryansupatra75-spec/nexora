-- Revoke direct RPC execute permission on the auth trigger function.
-- Postgres triggers continue executing handle_new_user() normally.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
