# NEXORA — Editorial Edition

An ownable visual identity for a real-world social network. The supplied
references influenced the energetic poster hierarchy and handmade editorial
feel, but none of their interfaces, art, characters, logos or text were copied.
The app remains NEXORA, with existing Android-first functionality.

## Shared visual system

| Role | Color |
| --- | --- |
| Paper canvas | #F5EFE2 |
| Ivory card | #FFFBF2 |
| Muted paper / field surface | #E8E0D1 |
| Forest green primary | #183C32 |
| Marigold feature accent | #F4C842 |
| Persimmon orange | #E05B2E |
| Sage | #B8C9AC |
| Ink text | #181B17 |
| Secondary text | #46554B |

- Primary CTA: forest green with ivory text; use marigold for a feature surface
  with dark ink text, not small yellow type on white.
- Typography: Barlow Condensed Bold for punchy poster titles and large counts,
  Playfair Display Bold for editorial headlines, Caveat Bold only for brief
  personal accent text. The normal Android sans stays the body font for
  readable settings, forms, profiles and chats. Fonts are bundled with their
  respective SIL Open Font Licenses and registered in the app.
- Spacing: 4/8/12/16/20/24/32 dp. 48 dp minimum touch target; generous form margins.
  Cards use readable outlines and small radii, not heavy neon blur.
- Artwork: two original illustrations of adults networking at a café and
  collaborating in a studio. Decorative illustrations are distinct from
  actual discovered member profiles and never represent fake live data.
- Logo: original N mark in forest/persimmon, with marigold launcher icon.
- Bottom navigation: Nearby, Explore, Network, Messages, Profile. Forest
  background, yellow active indicator, existing live badge counts.
- Accessibility: respect font scaling, scroll small screens, use honest empty
  and error states. Keep labels for real actions.

## Screen treatment

| Flow | Visual treatment |
| --- | --- |
| Splash, welcome and onboarding | Illustrated magazine cover, big poster type, clear opt-in context and actions |
| Login, signup, recovery | Quiet ivory forms, serif titles, visible validation |
| Nearby / Living Network | Marigold radar panel, forest ink orbits, visible real status and controls |
| Discovery history and cards | Readable paper cards with real names, skills, avatars and status |
| Public/my profile | Natural photos, distinct cover treatment, serif identity headings and clear section hierarchy |
| Opportunity Radar and Skill Exchange | Editorial feature mastheads, studio art and clear actionable filters |
| Network and requests | True connection counts, strong headers, separate incoming/sent/accepted states |
| Messaging | Uncluttered inbox and high-contrast bubbles, actual delivery states |
| Notifications | Activity header and real unread counts, distinct read/readable states |
| Profile editors, media, privacy, settings, help, about | Consistent light paper, forest controls, semantic warning colors |

## Functional safety

All existing authentication, repository, Supabase, Android BLE, storage and
media wiring remains on the original feature branch baseline. This is a UI
redesign, not an unrequested backend rewrite. Discovery remains off by default.
Temporary BLE IDs are not promoted into fake person names. No fake profiles,
unverified network counts, exact-distance claims or AI assistant are added.

## Build validation

The editorial branch preserves the existing debug Android CI workflow.
The Dart sources are formatted using the pinned Flutter SDK. The workflow
checks formatting, blocks analysis errors and warnings, runs the complete
Flutter test suite and builds an APK.
The original main branch and release configuration are not changed.

## Profile, onboarding and motion update

- The tour advances with Next or Get Started. Skip exits it. Horizontal drags
  are disabled while the text can still scroll vertically.
- Each section's Done or Save commits its own changes. Basic profile fields
  retain a separate Save. Profile previews use the latest local edits.
- The connection view and public profile reuse ProfilePortfolio. Visibility
  settings, private projects and hidden links filter what is shown.
- Each account has a local profile snapshot and pending cloud changes.
  Pull down on Profile to retry a pending sync. Remote sharing requires
  the existing Supabase migrations, authenticated sessions and row policies.
  BLE advertisements never contain a full portfolio. A BLE-only user without
  cloud access can only see the short preview.
- The launcher and app use assets/brand/nexora.png, rendered from nexora.svg.
  The entrance respects the device's reduced-motion preference.
- Pull down at the top of the five tabs, notifications, public profiles or
  connection details to refresh. Refresh never initiates a Bluetooth scan.

### Two-device check

Use different accounts on two phones. Add a public and private project, an
offered skill, a wanted skill, a role, a school and a visible and hidden link.
Save each section, leave the editor, restart and check the entries. Enable
discovery on both phones, connect, open Connection and pull down. Verify only
shared entries appear. Edit and remove one entry, refresh again, and verify
the removal. Repeat with a network outage during Save and retry on Profile.
