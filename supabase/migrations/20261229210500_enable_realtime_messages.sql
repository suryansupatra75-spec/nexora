-- Enable Supabase Realtime postgres_changes for direct messages and connections.
-- RLS policies still strictly filter every delivered event to authorized participants.
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.connections;
