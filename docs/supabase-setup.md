# NEXORA — Supabase Setup Guide (Phase 2)

## 1. Create Supabase Project
1. Create a new project in the Supabase Dashboard.
2. Copy the **Project URL** and **anon public key** (NEVER copy `service_role` into Flutter).

## 2. Apply Database Schema & RLS
Run the migration file in `supabase/migrations/20261224000001_initial_schema.sql` using either:
- **Supabase SQL Editor**, or
- **Supabase CLI**:
  ```bash
  supabase link --project-ref YOUR_PROJECT_REF
  supabase db push
  ```

Verify all **11 tables** have RLS enabled:
`profiles`, `blocks`, `reports`, `connections`, `skills`, `user_skills`, `ble_ephemeral_tokens`, `messages`, `opportunities`, `opportunity_interests`, `skill_exchange_requests`.

## 3. Deploy Edge Function (Account Deletion)
```bash
supabase functions deploy delete-account
```
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` are injected automatically by Supabase Edge Functions runtime.

## 4. Run Flutter App with Public Runtime Config
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Without `--dart-define` values, the app runs safely in unconfigured preview mode so CI builds and widget tests stay green without embedded secrets.
