# SSC Door OpenClose — Safe Modularisation Plan

## Audit Summary

The existing `lib/` directory contains 13 Dart files and several oversized feature aggregators:

- `app_screens.dart` (2013 lines): app shell, Home, Event Log, QR scanner, Profile, update dialog/download UI, profile menu widgets, and bottom navigation.
- `main.dart` (664 lines): Firebase/bootstrap, login, profile gate/setup/error screens, and app entry widgets.
- `admin_screens.dart` (1135 lines): admin dashboard, door editor, admin cards, and QR-generator navigation.
- `door_screens.dart` (345 lines): door collection and door details/status operations.
- `qr_generator_screens.dart` (576 lines): QR generator screen and PDF/print helpers.
- `event_history_report.dart` (266 lines): event-history models, cycle pairing, CSV, and XLSX generation.
- `app_update.dart` (125 lines): stable-release lookup and semantic version parsing.
- `door_model.dart`, `user_profile.dart`, `app_theme.dart`, `reusable_widgets.dart`, `admin_config.dart`, and `firebase_options.dart` are existing models/config/theme/support files.

## Current Navigation and Feature Map

- `main()` initializes Firebase and starts `MyApp`.
- `AuthGate` selects login or `ProfileGate` from Firebase Auth state.
- `ProfileGate` reads `users/{uid}` and routes to setup, error, or `AppShell`.
- `AppShell` preserves the IndexedStack bottom-navigation order: Home, Event (monitor/admin), Scan, Profile, Admin (admin only).
- Home opens `DoorCollectionPage` for MALL or HYPER.
- QR scanning resolves `doors/{qrId}` and opens `DoorDetailsPage`.
- Door details changes status and writes `doors/{documentId}` plus `door_history/{doc}` in a transaction.
- Admin opens `DoorEditorSheet` and embeds `QrGeneratorPage` in the Admin page.
- Event Log reads `door_history`, resolves `doors/{qrId}`, exports CSV, and uses the existing cycling logic.
- Profile edits `users/{uid}/name` and exposes app-update checking.

## Target Structure

```text
lib/
├── main.dart
├── firebase_options.dart
├── screens/
│   ├── app_shell.dart
│   ├── home_page.dart
│   ├── event_log_page.dart
│   ├── qr_scanner_page.dart
│   ├── profile_page.dart
│   ├── auth/
│   │   ├── auth_gate.dart
│   │   ├── login_page.dart
│   │   ├── profile_gate.dart
│   │   ├── user_setup_page.dart
│   │   └── profile_error_page.dart
│   ├── admin/
│   │   ├── admin_page.dart
│   │   └── door_editor_sheet.dart
│   └── doors/
│       ├── door_collection_page.dart
│       └── door_details_page.dart
├── widgets/
│   ├── bottom_navigation_bar.dart
│   ├── opened_door_tile.dart
│   ├── home_shortcut.dart
│   └── reusable_widgets.dart
├── models/
│   ├── door_model.dart
│   └── user_profile.dart
├── services/
│   ├── app_update_service.dart
│   └── event_history_service.dart
└── theme/
    └── app_theme.dart
```

## Business Areas and Collections

- Door reads/updates/status transactions: `screens/doors/door_details_page.dart` and `models/door_model.dart`.
- Firestore collections: `doors`, `door_history`, `users`, `door_qr_index`, and `door_admin_audit`; collection and document structure remain unchanged.
- QR mappings and scanning: `screens/qr_scanner_page.dart` and `screens/admin/qr_generator_page.dart`.
- Event history pairing/export: `services/event_history_service.dart`; UI filtering/export controls remain in `screens/event_log_page.dart`.
- App update lookup/download: `services/app_update_service.dart`; update UI behavior remains in existing app/profile surfaces.
- Authorization: `admin_config.dart` and role checks remain unchanged.

## Safe Migration Stages

1. Create dedicated folders and compatibility exports.
2. Move models, theme, reusable widgets, app-update logic, and event-history logic first.
3. Split `door_screens.dart` into collection/details pages.
4. Split `app_screens.dart` into app shell, home, event log, scanner, profile, and widgets.
5. Split `admin_screens.dart` into admin page and door editor sheet.
6. Move QR generator into `screens/admin/qr_generator_page.dart`.
7. Split authentication/error/setup screens out of `main.dart`.
8. Remove old implementation files only after imports compile and tests/analyze pass.
9. Add `PROJECT_STRUCTURE.md` and update test imports.
10. Run analyze, tests, and Android debug build.

## Safety Rules

- No UI redesign or copy/text/layout changes.
- No route order or IndexedStack order changes.
- No admin-role or active-user rule changes.
- No changes to Firestore collection names, field names, QR mappings, or transactions.
- No app-update endpoint or download behavior changes.
- No data mutations are performed during migration.
- Preserve public class names while moving them.
- Keep compatibility exports until all workspace imports are migrated.

## Baseline Status

- `flutter analyze`: 15 existing `info` findings, no migration changes applied.
- `flutter test`: 21 tests pass and 1 existing event-history grouping test fails.
