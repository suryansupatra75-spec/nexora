# NEXORA

A futuristic, privacy-first, real-world social networking app (**Android first**, iOS-ready) that helps people discover relevant people, skills, and opportunities nearby.

## MVP Scope (P0)
- **Authentication & Profile:** Supabase Auth, profiles, interests, privacy controls, account deletion
- **Living Network (BLE):** Opt-in nearby discovery (**OFF by default**), rotating temporary IDs, Android Kotlin native BLE layer
- **Opportunity Radar:** `I NEED` / `I OFFER` feed, search, filters, express interest
- **Skill Exchange:** Offered & wanted skills, complementary matching, swap requests
- **Connections & Messaging:** Requests, accept/reject, block/report, Realtime 1:1 chat, FCM notifications

## Tech Stack
- **Mobile:** Flutter + Dart (Material 3 dark theme)
- **Android BLE:** Native Kotlin via `MethodChannel` / `EventChannel`
- **Backend:** Supabase (PostgreSQL + RLS, Auth, Realtime, Edge Functions)
- **Notifications:** Firebase Cloud Messaging (FCM)
- **Design:** Google Stitch (`docs/DESIGN.md`)
- **CI:** GitHub Actions (`.github/workflows/android-ci.yml`)

## Documentation
- [Design System & Stitch Inventory](docs/DESIGN.md)
- [Architecture Overview](docs/architecture.md)

## Local Setup (Android)
1. Install **Flutter SDK** (`>=3.24`), **JDK 17**, and **Android Studio / Android SDK**.
2. Copy `.env.example` to `.env` and populate public Supabase client values (when Phase 2 begins).
3. Run:
   ```bash
   flutter pub get
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   flutter build apk --debug
   ```

## Security & Privacy Rules
- Never commit API keys, `.env`, `google-services.json`, or Supabase `service_role` keys.
- BLE discovery is **OFF by default**, uses rotating temporary IDs, broadcasts no personal data, and never claims exact meter distances.
