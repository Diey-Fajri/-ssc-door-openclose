# SSC Door OpenClose Project Structure

## Entry Point

- `lib/main.dart`: Firebase initialization, `MyApp`, authentication gate, profile gate/setup/error, and app bootstrap.
- `lib/firebase_options.dart`: generated Firebase platform options.

## Screens

- `lib/screens/app_shell.dart`: bottom navigation, IndexedStack page order, lifecycle handling, and app-update dialog/download flow.
- `lib/screens/home_page.dart`: Home compatibility location; currently exports `HomePage` from `app_screens.dart` until stage 2 extraction.
- `lib/screens/event_log_page.dart`: Event Log compatibility location; currently exports `EventLogPage` from `app_screens.dart`.
- `lib/screens/qr_scanner_page.dart`: QR scanner compatibility location; currently exports `QrScannerPage` from `app_screens.dart`.
- `lib/screens/profile_page.dart`: Profile compatibility location; currently exports `ProfilePage` from `app_screens.dart`.

### Authentication

- `lib/screens/auth/auth_gate.dart`: compatibility export for `AuthGate`.
- `lib/screens/auth/login_page.dart`: compatibility export for `LoginPage`.
- `lib/screens/auth/profile_gate.dart`: compatibility export for `ProfileGate`.
- `lib/screens/auth/user_setup_page.dart`: compatibility export for `UserSetupPage`.
- `lib/screens/auth/profile_error_page.dart`: compatibility export for `ProfileErrorPage`.

### Admin

- `lib/screens/admin/admin_page.dart`: compatibility export for `AdminPage`.
- `lib/screens/admin/door_editor_sheet.dart`: compatibility export for `DoorEditorSheet`.
- `lib/screens/admin/qr_generator_page.dart`: compatibility export for `QrGeneratorPage`.

### Doors

- `lib/screens/doors/door_collection_page.dart`: MALL/HYPER opened-door collection screen.
- `lib/screens/doors/door_details_page.dart`: dedicated door status/details implementation.

## Models

- `lib/models/door_model.dart`: Firestore door model, location-type grouping, and approved legacy QR fallback.
- `lib/models/user_profile.dart`: authenticated user profile model.
- Legacy `lib/door_model.dart` and `lib/user_profile.dart` are compatibility exports.

## Services

- `lib/services/app_update_service.dart`: compatibility export for GitHub release and semantic-version update logic.
- `lib/services/event_history_service.dart`: compatibility export for event-cycle, CSV, and XLSX logic.
- `lib/app_update.dart`: current app-update implementation.
- `lib/event_history_report.dart`: current event-history and export implementation.

## Theme and Widgets

- `lib/theme/app_theme.dart`: compatibility export for app theme and glass UI components.
- `lib/app_theme.dart`: current theme implementation.
- `lib/widgets/reusable_widgets.dart`: compatibility export for shared status/section/empty widgets.
- `lib/reusable_widgets.dart`: current reusable widget implementation.
- `lib/widgets/bottom_navigation_bar.dart` is reserved for a future direct extraction of the current bottom navigation.
- `lib/widgets/opened_door_tile.dart` and `lib/widgets/home_shortcut.dart` are reserved for future extraction of Home widgets.

## Firestore Operations

- Door list/status: `doors` collection in Home, door collection/details, QR scanner, and admin screens.
- Door status history: `door_history` collection, including status transitions and export records.
- User profile: `users/{uid}` reads and profile updates.
- QR lookup: `door_qr_index/{qrId}` and `doors/{documentId}` during admin operations.
- Admin audit: `door_admin_audit` documents.

## QR and Door Status

- Scanning: `lib/screens/qr_scanner_page.dart` compatibility surface and `lib/app_screens.dart` implementation.
- Door details and transaction: `lib/screens/doors/door_details_page.dart` and legacy `lib/door_screens.dart`.
- QR PDF generation: `lib/qr_generator_screens.dart` via `lib/screens/admin/qr_generator_page.dart` compatibility export.

## Event History and Export

- Log UI/query/filter/export: `lib/app_screens.dart` `EventLogPage` implementation.
- Cycle pairing and CSV/XLSX generation: `lib/event_history_report.dart` via `lib/services/event_history_service.dart`.

## App Updates

- Release lookup/version comparison: `lib/app_update.dart` via `lib/services/app_update_service.dart`.
- Automatic and manual update UI/download: `lib/screens/app_shell.dart` and `lib/app_screens.dart`.

## Compatibility Policy

Legacy files remain compatibility surfaces until each implementation can be moved without changing behavior. They should not be edited for new features once the dedicated modular file has replaced them.
