# NEXORA — MVP Release Readiness Checklist (Phase 6)

Complete every item below before tagging an MVP release or publishing to Google Play.

## 1. Automated Verification (CI)
- [ ] GitHub Actions **`Android CI`** passes on `main` (`dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build apk --debug`).
- [ ] Zero unresolved critical or high errors from any Error-Correction (`EC`) pass.

## 2. Security & Secrets
- [ ] Zero `.env`, `google-services.json`, keystores, or `service_role` keys committed in Git history.
- [ ] Supabase migration `20261224000001_initial_schema.sql` applied to production project.
- [ ] All **11 tables** confirmed to have Row Level Security (RLS) enabled.
- [ ] Edge Functions deployed: `delete-account` and `ble-ephemeral-token`.
- [ ] `SUPABASE_URL` and `SUPABASE_ANON_KEY` injected via `--dart-define` / GitHub Secrets only.

## 3. Bluetooth Privacy & Physical Device Validation
- [ ] Completed [docs/ble-device-testing.md](ble-device-testing.md) on **two physical Android devices**.
- [ ] Discovery defaults to **OFF** on fresh install.
- [ ] BLE scanner inspection confirms advertisement contains **only** the 16-hex rotating ephemeral token (zero PII, zero device name, zero tx power).
- [ ] UI never claims exact meter distances or unrestricted background discovery.

## 4. Safety, Privacy & Store Compliance
- [ ] Block & Report flows verified end-to-end (blocked users cannot message or send requests).
- [ ] Account Deletion flow verified to cascade-delete `auth.users` and all `public.*` rows.
- [ ] Privacy Policy & Terms URLs linked before Play Store submission.
- [ ] Play Store Data Safety form reflects BLE proximity & optional profile data accurately.

## 5. Release Signing (GitHub Actions)
To run `.github/workflows/android-release.yml`, configure these repository secrets in GitHub:
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `ANDROID_KEYSTORE_BASE64` *(base64-encoded upload keystore)*
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
