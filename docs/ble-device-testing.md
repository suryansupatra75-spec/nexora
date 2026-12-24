# NEXORA — Two-Device Android BLE Test Checklist (Phase 3)

Android emulators cannot reliably advertise or scan Bluetooth Low Energy (BLE) packets. Run this checklist on **two physical Android devices** (Android 12+ recommended; API 24 minimum) before approving Living Network for release.

## Setup
- Install the debug APK built by GitHub Actions (or `flutter build apk --debug`) on **Device A** and **Device B**.
- Ensure Bluetooth is toggled ON on both devices.
- Keep both devices unlocked within the same room (~2–5 m apart).

## Checks
1. **Default OFF:** Fresh install opens with discovery status **`Discovery Off (Default)`**. Verify neither device detects the other.
2. **Permission Prompt:** Tap **Start Discovery** on Device A. Confirm Android requests Nearby Devices (`BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`).
3. **Permission Denied Recovery:** Deny permissions once and confirm NEXORA displays the **Permission Required** card with an **Open Settings** action and does **not** crash.
4. **Bluetooth Off Recovery:** Turn Bluetooth OFF in Android settings, tap **Start Discovery**, and confirm NEXORA shows **Bluetooth is Off** status cleanly.
5. **Opt-in Discovery:** Enable permissions & Bluetooth on both devices and tap **Start Discovery**. Confirm each device emits a sanitized `ephemeralId` signal over service UUID `7e3a0001-6e65-786f-7261-000000000001`.
6. **Privacy Verification:** Use a BLE scanner utility (e.g., nRF Connect) to confirm the advertisement packet contains **only** the 16-char hex rotating token — no email, name, phone, or exact meter claims.
7. **Pause & Stop:** Tap **Pause Discovery** and **Stop** on Device A; confirm advertising/scanning stops immediately and Device B stops receiving new updates for Device A.
8. **Lifecycle Safety:** Background or close the app; confirm no crash and no leaked callbacks on return.
