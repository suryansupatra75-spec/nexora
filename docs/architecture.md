# NEXORA — Architecture Overview

**Version:** 1.0 (Phase 1 Foundation)  
**Primary Target:** Android (Kotlin BLE bridge + Flutter UI), structured for future iOS CoreBluetooth parity.

---

## 1. Repository Layout

```text
nexora/
├── .github/workflows/android-ci.yml   # Format, analyze, test, debug APK CI
├── docs/
│   ├── DESIGN.md                      # Canonical tokens & Stitch screen IDs
│   └── architecture.md                # This document
├── android/                           # Android host & isolated Kotlin BLE layer
│   └── app/src/main/kotlin/com/nexora/app/
│       ├── MainActivity.kt            # FlutterEngine + channel registration
│       └── ble/BleBridge.kt           # Native BLE boundary (stubbed in Phase 1)
├── lib/
│   ├── main.dart                      # Entrypoint
│   ├── app/
│   │   ├── app.dart                   # MaterialApp + theme binding
│   │   └── app_shell.dart             # Persistent 5-tab navigation shell
│   ├── core/
│   │   ├── ble/
│   │   │   ├── ble_models.dart        # DiscoveryState, NearbySignal
│   │   │   └── ble_service.dart       # Abstract interface + platform impl
│   │   ├── theme/
│   │   │   ├── nexora_colors.dart     # Canonical hex palette from DESIGN.md
│   │   │   └── nexora_theme.dart      # Material 3 dark ThemeData
│   │   └── widgets/
│   │       ├── nexora_logo.dart       # Original geometric N-node vector mark
│   │       └── state_cards.dart       # Loading, empty, offline, permission, error
│   └── features/
│       ├── nearby/nearby_screen.dart
│       ├── explore/explore_screen.dart
│       ├── network/network_screen.dart
│       ├── messages/messages_screen.dart
│       └── profile/profile_screen.dart
└── test/
    ├── ble_service_test.dart
    └── app_shell_test.dart
```

---

## 2. Native BLE Boundary (Android-First, iOS-Ready)

Flutter UI never imports Android Bluetooth APIs or handles raw scan records directly.

- **MethodChannel:** `com.nexora.app/ble`
  - `getStatus` → returns `{ "state": "idle" | "active" | "paused" | "unsupported" }`
  - `startDiscovery` → `{ "ephemeralId": "<rotating-hex>" }` (Phase 3 enforces runtime permissions + backend-issued rotating ID)
  - `pauseDiscovery`
  - `stopDiscovery`
- **EventChannel:** `com.nexora.app/ble/events`
  - Streams sanitized `{ "ephemeralId": String, "seenAtIso": String, "approxBand": "nearby" }` events.
  - **Never** includes exact meter distance estimates, MAC addresses, email, phone, or profile PII.

Phase 1 ships a safe, deterministic stub implementation in `BleBridge.kt` so CI compiles cleanly without requesting live Bluetooth hardware access. Phase 3 replaces the stub with real `BluetoothLeAdvertiser` / `BluetoothLeScanner` logic and Android runtime permission handling.

---

## 3. Planned Backend Boundary (Phase 2+)

- **Supabase PostgreSQL + RLS:** Every table protected by Row Level Security policies.
- **Supabase Auth:** Session management, password recovery, and account deletion flow.
- **Supabase Edge Functions:** Issue & resolve rotating temporary BLE IDs without exposing raw user mappings.
- **Secrets:** Only public client URL + anon key are supplied via runtime config; `service_role` keys stay server-side only.
