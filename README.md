# NEXORA

An editorial, privacy-first, real-world social networking app (**Android first**, iOS-ready) that helps people discover relevant people, skills, and opportunities nearby.

## MVP Scope (P0)
- **Authentication & Profile:** Auth flows, profiles, interests, privacy controls, account deletion
- **Living Network (BLE):** Opt-in nearby discovery (**OFF by default**), rotating temporary IDs, Android Kotlin native BLE advertiser/scanner
- **Opportunity Radar:** `I NEED` / `I OFFER` feed, search, filters, creation, express interest
- **Skill Exchange:** Offered & wanted skills, complementary matching, swap requests
- **Connections & Messaging:** Requests, accept/reject, block/report, 1:1 chat threads

## Tech Stack
- **Mobile:** Flutter + Dart (Material 3 dark theme)
- **Android BLE:** Native Kotlin via `MethodChannel` / `EventChannel`
- **Backend:** Supabase (PostgreSQL + RLS, Auth, Realtime, Edge Functions)
- **Notifications:** Firebase Cloud Messaging (FCM — planned backend wiring)
- **Design:** Google Stitch (`docs/DESIGN.md`)
- **CI/CD:** GitHub Actions (`.github/workflows/android-ci.yml` & `.github/workflows/android-release.yml`)

## Project Phases (7 Total)
| Phase | Scope | Status |
|---|---|---|
| Phase 0 | Design System & Stitch Screens (14 screens + `DESIGN.md`) | Done |
| Phase 1 | Repo Foundation, Flutter Scaffold, BLE Stub & Android CI | Done (`main`) |
| Phase 2 | Supabase Schema (11 tables + RLS), `delete-account` EF, Auth/Profile Flows | Done (`feat/phase-2-supabase-auth`) |
| Phase 3 | Android Kotlin BLE Advertiser/Scanner, `ble-ephemeral-token` EF & Nearby Filters | Done (`feat/phase-3-living-network`) |
| Phase 4 | Connections, Block/Report Safety Sheet, Messages & 1:1 Chat | Done (`feat/phase-4-network-messaging`) |
| Phase 5 | Opportunity Radar (`I NEED`/`I OFFER`) & Skill Exchange Matching | Done (`feat/phase-5-opportunities-skills`) |
| Phase 6 | MVP Hardening, Release Checklist & Release AAB Workflow | Done (`feat/phase-6-release-readiness`) |

## Documentation
- [Design System & Stitch Inventory](docs/DESIGN.md)
- [Architecture Overview](docs/architecture.md)
- [Supabase Setup Guide](docs/supabase-setup.md)
- [Two-Device Android BLE Test Checklist](docs/ble-device-testing.md)
- [MVP Release Readiness Checklist](docs/release-checklist.md)

## Local Setup (Android)
1. Install **Flutter SDK** (`>=3.24`), **JDK 17**, and **Android Studio / Android SDK**.
2. Copy `.env.example` to `.env` and populate public Supabase client values when wiring live backend auth.
3. Run:
   ```bash
   flutter pub get
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   flutter build apk --debug
   ```

## Security & Privacy Rules
- Never commit API keys, `.env`, `google-services.json`, keystores, or Supabase `service_role` keys.
- BLE discovery is **OFF by default**, uses rotating temporary IDs, broadcasts no personal data, and never claims exact meter distances.


## Editorial edition

This feature branch introduces the independent cream/forest/marigold editorial design, bundled OFL font families, original illustrations, refreshed Android icon, and redesigned presentation screens. Existing BLE and backend wiring is preserved. See `docs/DESIGN.md` and the Android CI run for validation.
