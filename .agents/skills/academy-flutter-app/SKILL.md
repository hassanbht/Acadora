---
name: academy-flutter-app
description: Conventions for the Academy OS Flutter client — one codebase serving student, parent, teacher, reception and kiosk experiences, with RTL Persian UI, Jalali dates, Riverpod state, Drift offline storage and capability-based navigation. Use this skill whenever writing, editing or reviewing any Dart/Flutter code, adding a screen, touching localization, theming, or wiring a repository in this repo. Load it before creating any new widget or feature folder.
---

# Academy OS — Flutter Client

## One codebase, several experiences

After login the server returns `capabilities[]`. The app picks a Shell:
`student_shell · parent_shell · teacher_shell · staff_shell · kiosk_shell`.
A user can hold several (parent AND teacher) → show the Profile Switcher.

```dart
// WRONG
if (user.role == 'Teacher') { ... }
// RIGHT
if (session.can(Capability.attendanceFinalize)) { ... }
```

## Structure

```
lib/core/       di, network, storage, theme, l10n, jalali, result
lib/data/       drift/, dto/, repository/, sync/
lib/features/<feature>/  {presentation, application, domain}
lib/experiences/  *_shell.dart
```

## Rules

- **No domain logic in widgets.** Widgets read state and dispatch intents.
- **No direct Dio calls from UI.** Always through a repository.
- **Every user write goes to Drift + the outbox first**, then syncs. The UI never blocks on the network. See `academy-offline-sync`.
- **No hardcoded strings.** `fa` is the source of truth in `l10n/app_fa.arb`; `en` must stay at parity. A missing `en` key fails CI.
- **No `DateTime.now()` in the UI layer** — use the injected clock and `JalaliFormatter`.
- State: Riverpod. Async state via `AsyncValue`; render loading/error/data explicitly — never a bare spinner with no error path.
- Errors: map the backend error code to a localized message through a single `ErrorMapper`. Never show a raw exception.

## RTL & typography

- App is RTL by default; wrap LTR fragments (IDs, IBAN, phone) in `Directionality(TextDirection.ltr)`.
- Font: Vazirmatn. Persian digits for display, Latin digits for input fields and copyable values.
- Dates: Jalali everywhere in UI. Week starts Saturday. Use the shared `JalaliCalendarWidget`, not a third-party Gregorian picker.

## Performance targets (these are requirements, not aspirations)

| Screen | Target |
|---|---|
| Teacher attendance, 20 students | full flow under 20 seconds |
| Person search results | under 200 ms on cached data |
| App cold start to today's classes | under 2.5 s on a mid-range Android |

Attendance list must render from local Drift data first, then reconcile — never show an empty state while waiting for the network.

## Platform notes

- Push provider is behind an interface; do not hard-depend on FCM (unreliable in Iran).
- Android distribution: Cafe Bazaar + direct APK. Handle "no Play Services" gracefully.
- Kiosk shell: keep screen awake, lock orientation, no back navigation, auto-recover after reboot.
