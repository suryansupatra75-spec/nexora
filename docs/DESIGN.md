# NEXORA — Design System & UI/UX Specification (`DESIGN.md`)

**Version:** 1.0 (Phase 0)  
**Target:** Android-first (Flutter + Material 3 dark theme), iOS-ready  
**Stitch Project ID:** `11159922652899545951`

---

## 1. Brand Identity

- **Name:** NEXORA
- **Tagline:** Real-world networking, powered by proximity and intent.
- **Style:** Futuristic, premium, minimal, calm dark UI.
- **Logo Concept:** Original geometric network mark — a stylized **N** constructed from 4–6 clean interconnected nodes and angled vector links inside a rounded hexagon/grid frame, colored with a subtle Electric Blue → Violet gradient (`#3B82F6` → `#8B5CF6`). No literal radar clutter inside the logo; legible down to `24×24 dp`.
- **Anti-Patterns:** Avoid excessive neon glows, heavy glass blur everywhere, gratuitous looping animations, cluttered card density, or fake distance readouts (`"2.3 m away"`).

---

## 2. Color Tokens

| Token | Hex | Role |
|---|---|---|
| `bg.canvas` | `#060A14` | Primary deep navy/black app background |
| `bg.surface` | `#0C1322` | Cards, bottom navigation bar, sheets |
| `bg.surfaceElevated` | `#121C32` | Modals, active cards, input fields |
| `border.subtle` | `#1E293B` | 1 px hairlines, dividers, card outlines |
| `border.focus` | `#3B82F6` | Focused inputs, active radar ring |
| `brand.primary` | `#3B82F6` | Electric Blue — primary CTAs, active tabs |
| `brand.primaryHover` | `#60A5FA` | Pressed/highlight state |
| `brand.secondary` | `#8B5CF6` | Violet — secondary accents, Skill Exchange |
| `brand.accent` | `#38BDF8` | Subtle cyan-blue signal highlights (`I OFFER`) |
| `text.primary` | `#F1F5F9` | Headlines, body titles, primary values |
| `text.secondary` | `#94A3B8` | Metadata, timestamps, subtitles |
| `text.muted` | `#64748B` | Placeholders, disabled labels |
| `status.success` | `#22C55E` | Active discovery dot, accepted state |
| `status.warning` | `#F59E0B` | Paused discovery, pending request |
| `status.error` | `#EF4444` | Errors, destructive actions, block/report |
| `badge.need` | `#8B5CF6` (18% bg) | `I NEED` opportunity tag |
| `badge.offer` | `#3B82F6` (18% bg) | `I OFFER` opportunity tag |

**Contrast check:** `#F1F5F9` on `#060A14` ≈ 17.8:1 (AAA); `#94A3B8` on `#0C1322` ≈ 6.7:1 (AA+); `#FFFFFF` on `#2563EB` ≈ 5.1:1 (AA).

---

## 3. Typography & Spacing

- **Headline Font:** `Space Grotesk` (Geometric, modern, futuristic sans-serif)
- **Body / Label Font:** `Inter` (High legibility at small Android densities)
- **Scale:**
  - `display-lg`: 32 sp / 38 sp, SemiBold (`Space Grotesk`, `-0.02em`)
  - `title-lg`: 22 sp / 28 sp, SemiBold (`Space Grotesk`, `-0.01em`)
  - `title-md`: 16 sp / 22 sp, SemiBold (`Inter`)
  - `body-md`: 14 sp / 20 sp, Regular (`Inter`)
  - `body-sm`: 13 sp / 18 sp, Regular (`Inter`)
  - `label-md`: 12 sp / 16 sp, Medium (`Inter`, `+0.02em`)
  - `label-sm`: 11 sp / 14 sp, Medium (`Inter`, `+0.04em`)
- **Spacing grid:** 4 dp base (`4, 8, 12, 16, 20, 24, 32 dp`).
- **Corner radius:** Inputs `12 dp`, cards `16 dp`, bottom sheets `24 dp`, pills/chips/buttons `999 dp` (or `12 dp` for full-width CTAs).
- **Touch targets:** Minimum `48×48 dp` for every interactive control.

---

## 4. Persistent Navigation Shell

Bottom navigation bar (`68 dp` height + safe area inset, `#0C1322` background with `#1E293B` top hairline) across all 5 primary screens:

1. **Nearby** (radar/pulse icon) — Living Network discovery hub
2. **Explore** (compass/sparkles icon) — Opportunity Radar & Skill Exchange entry
3. **Network** (users/nodes icon) — Connection requests & accepted connections
4. **Messages** (chat bubble icon + unread dot) — Conversation list
5. **Profile** (user circle icon) — My Profile, skills, settings

---

## 5. Required Screen Inventory (27 Core Screens + 5 States)

### A. Onboarding & Auth
1. Splash screen
2. Welcome screen
3. Sign up
4. Login
5. Interest onboarding
6. Profile creation
7. Discovery privacy explanation (explicit opt-in; **discovery OFF by default**)
8. Bluetooth permissions prompt

### B. Living Network (Tab 1)
9. Nearby radar (home — default + active states; no fake exact-distance claims)
10. Nearby people list (with interest/skill/goal filter chips)
11. Public profile

### C. Network & Safety (Tab 3)
12. Connection requests
13. Connections list (with search)
14. Report / block user modal/screen

### D. Messaging (Tab 4)
15. Messages list (with search, timestamps, unread badges)
16. Chat screen (1:1 messaging)

### E. Profile & Settings (Tab 5)
17. My profile
18. Edit profile
19. Settings
20. Privacy settings
21. Notifications

### F. Explore — Opportunity Radar (Tab 2)
22. Opportunity feed (`I NEED` / `I OFFER` filters + category chips)
23. Create opportunity
24. Opportunity details

### G. Skill Exchange (Linked from Explore & Profile)
25. Skill Exchange dashboard
26. Add / edit skills (can teach / want to learn)
27. Skill match details

### H. Mandatory Cross-Cutting UI States
- **Loading** (dark skeleton shimmer cards)
- **Empty** (clear illustration/icon + single actionable CTA)
- **Offline** (non-blocking banner + retry action)
- **Permission Denied** (Bluetooth/Location explanation + open settings CTA)
- **Error** (concise message + retry CTA, no raw stack traces)

---

## 6. Privacy & BLE UX Rules (Design-Level)

- Discovery starts **OFF** until explicitly enabled by the user.
- Active discovery displays a persistent status indicator and an immediate **Stop / Pause** control.
- Nearby cards show **approximate proximity / recently seen** indicators only (never exact meter distances).
- Personal email, phone, or device IDs are never shown on discovery cards.
- Every primary action must map to a real MVP feature (no decorative dead buttons).

---

## 7. Generated Stitch Screen Inventory (Phase 0)

**Stitch Project:** `NEXORA — Android App` (`projects/11159922652899545951`)  
**Design System Asset:** `assets/10150641764996418128` (`NEXORA Dark Futuristic`)

| # | Screen Title | Stitch Screen ID | Nav Shell |
|---|---|---|---|
| 1 | NEXORA - Nearby Radar | `c587eb29a7784f9bba026328cfba2deb` | 5-tab (`Nearby` active) |
| 2 | NEXORA - Explore / Opportunity Radar | `aa777823a82f4ce0988eeac9f78452a8` | 5-tab (`Explore` active) |
| 3 | NEXORA - Network | `c2bf0b1ca15b46da8267dc6da0e3dc9b` | 5-tab (`Network` active) |
| 4 | NEXORA - Messages | `f7a407560ab048d79abb30a3058ea995` | 5-tab (`Messages` active) |
| 5 | NEXORA - My Profile | `93c287c5e6f443689c1fcaba7e460ad0` | 5-tab (`Profile` active) |
| 6 | NEXORA - Welcome | `35905f8e32024f4a80c248b7d711f32e` | Onboarding (no bar) |
| 7 | NEXORA - Login | `aa075aa7e20342da97d072bc211032a0` | Auth (no bar) |
| 8 | NEXORA - Discovery Privacy & Permissions | `912894ce3de6419bbddf1cf26eb9a867` | Onboarding (no bar) |
| 9 | NEXORA - Chat Thread | `61667819fdba4170b172bb08e54ede80` | Detail (no bar) |
| 10 | NEXORA - Skill Exchange | `b20d1bb796b1464c9429ac51cc0b1315` | 5-tab (`Explore` active) |
| 11 | NEXORA - Create Opportunity | `1c560cc25f424a55a0087aa606aade29` | Modal/form (no bar) |
| 12 | NEXORA - Public Profile | `acce934bd1d442a2865a323ceebed200` | Detail (no bar) |
| 13 | NEXORA - Privacy Settings | `6a931b4b21b8460eafa18195b9988662` | Settings (no bar) |
| 14 | NEXORA - UI States | `f04f1f10456444ada6796c1568932f6e` | Reference sheet (5 states) |

### Phase 0 EC Token Normalization Note
Stitch's Material 3 tonal derivation shifted `background` slightly from `#060A14` to `#070E1D` and `roundness` to `ROUND_EIGHT` on generated screen themes. In Phase 1, Flutter's `ThemeData` will pin the canonical tokens from Section 2 (`#060A14`, `#0C1322`, `#1E293B`, `#3B82F6`, `#8B5CF6`) and Section 3 (`16 dp` cards, `12 dp` inputs).

