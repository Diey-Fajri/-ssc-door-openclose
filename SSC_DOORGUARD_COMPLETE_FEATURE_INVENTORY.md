# SSC DoorGuard – Complete Application Feature Inventory

**Inspection date:** 2026-12-10  
**Scope:** Source-code and configuration inspection only. No application source, Firestore data, security rules, users, QR IDs, or settings were changed.

## 1. Application Overview

| Item | Verified value |
|---|---|
| Application name | **SSC DoorGuard** |
| Pub/package name | `ssc_door_openclose` |
| Android application ID / package ID | `com.example.ssc_door_openclose` |
| Android namespace | `com.example.ssc_door_openclose` |
| App version | `1.0.0` |
| Android build number / version code | `1` |
| Pubspec version | `1.0.0+1` |
| Flutter | `3.44.4` stable |
| Dart | `3.12.2` |
| Firebase project ID | `ssc-door-openclose` |
| GitHub repository | `Diey-Fajri/-ssc-door-openclose` |
| GitHub URL | `https://github.com/Diey-Fajri/-ssc-door-openclose` |
| Android compile SDK | 36 (Flutter 3.44.4 default) |
| Android target SDK | 36 (Flutter 3.44.4 default) |
| Android minimum SDK | 24 (Flutter 3.44.4 default) |
| Android NDK | `28.2.13676358` (Flutter default) |
| Java/Kotlin target | Java 17 / JVM target 17 |
| Release signing | Optional external release signing properties; otherwise Android debug signing is used |

The app is also runnable as a Windows app in the workspace and has Android plus Windows Firebase configuration. iOS, macOS, and Linux implementations are not configured by `firebase_options.dart` and their runtime paths return unsupported-platform errors. The web path is also unsupported by the current Firebase options.

## 2. Complete Screen Inventory

### 2.1 Authentication and startup screens

| Screen | Purpose | Buttons/actions | Information displayed | Permissions/authorization | Firestore data |
|---|---|---|---|---|---|
| Firebase initialization / error app | Starts Firebase or displays initialization failure | Sign-out may be shown on profile error; retry is not explicitly implemented | Initialization error text | None before Firebase initializes | None directly |
| Login | Authenticates an existing Firebase user | Email/password entry, password visibility toggle, remember-me checkbox, forgot-password button, Login, no registration button | SSC branding, login fields, validation and authentication errors | Firebase Authentication sign-in only | No direct Firestore access until authentication succeeds |
| ProfileGate loading/error state | Gates authenticated users based on their Firestore profile | Logout from profile error page | Loading indicator or profile/access error | Authenticated Firebase user | `users/{uid}` |
| User Setup / Registration screen | Completes a user record that exists but lacks name and Badge ID | Full Name, Badge ID, Save & Continue | Security-profile setup and save errors | Active authenticated profile where name or badge is empty | Updates `users/{uid}` name and badge |
| Logged-in fallback page | Basic logged-in screen present in code | Logout | Email, name, badge, role | Authenticated user | Uses already-loaded `UserProfile` |

**Registration caveat:** No public account-registration feature exists. New users must already have a Firebase Authentication account and an existing `users/{uid}` document. Firestore rules do not allow normal client-side creation of user documents.

### 2.2 Main navigation screens

The authenticated shell uses a bottom `NavigationBar`/`IndexedStack`.

| Screen | Purpose | Buttons/actions | Information displayed | Permissions/authorization | Firestore data |
|---|---|---|---|---|---|
| Home | Dashboard of currently opened doors | User header, Mall shortcut, Hyper shortcut, Admin-only Doors shortcut | System status, date/time, total opened doors, MALL/HYPER groups, door location, Door ID, opener name/time | Active profile required by profile gate | Live `doors` query for `status == opened` and `active == true`; live `door_history/{lastHistoryId}` |
| Mall Doors | Displays opened doors in the Mall effective category | Back navigation from app bar | Opened Mall door cards, location, Door ID, opening name/time, count | Active authenticated profile | `doors` + `door_history` |
| Hyper Doors | Displays opened doors in the Hyper effective category | Back navigation from app bar | Opened Hyper door cards, location, Door ID, opening name/time, count | Active authenticated profile | `doors` + `door_history` |
| QR Scanner | Scans a door QR and opens the matching door-details workflow | Camera frame, torch on/off, detected QR processing | Scan instructions, processing state, camera/error state | Active profile; any active-authenticated user can open scanner | Reads `doors/{qrId}`; changes status only via Door Details |
| Door Details | Performs OPEN/CLOSE operations for a scanned door | OPEN DOOR or CLOSE DOOR; back navigation | Location, Door ID, location, zone, QR ID, current status, last action and user/badge/time | Active profile + active door; fixed Firestore transition rules | Live `doors/{documentId}` and `door_history/{lastHistoryId}` |
| Event Log / History | View and export event history | Date filter, clear date filter, download options | Timeline, door location, previous/next status, user name, Badge ID, Malaysia date/time | Visible only to fixed UID administrator or profile role `leader`/`admin` in app navigation; Firestore rules allow read to every active profile | `door_history`, with door lookups from `doors` |
| Profile | Manage/profile view and account actions | Edit Profile, optional Admin Mode, Logout, about-update check | Initial/name/email, Badge ID, account status, app version, menu items | Active authenticated profile | `users/{uid}` update for name only |
| Admin Dashboard / Admin Management | View/filter/edit all doors and open QR generator | Add Door, QR Generator, search, Mall/Hyper filter, level filter, active/inactive filter, edit per door | Total doors, Mall count, Hyper count, inactive count, door list and status | Fixed administrator UID only in UI and Firestore rules | `doors` |

### 2.3 Secondary / modal screens

| Screen or component | Purpose | Available actions | Information displayed | Authorization | Data |
|---|---|---|---|---|---|
| Door Editor bottom sheet | Create or edit a door | Mall/Hyper choice, Door ID, QR ID, Location, Zone, Level, Door Group, Active switch, Cancel, Save/Update | Existing or new door values and validation errors | Fixed administrator UID | Transaction across `doors`, `door_qr_index`, `door_admin_audit` |
| QR Code Generator | Search/select and print QR labels | Search, Mall/Hyper/All filter, include inactive, select all/clear, Print All, Print Selected | QR preview, location, Door ID, Zone, active status, Mall/Hyper counts | Fixed administrator UID in UI and Firestore access | `doors` |
| Export Event Log bottom sheet | Choose CSV export scope | Date-to-date, all dates, latest 500 | Export option descriptions | Event Log users | `door_history` and `doors` |
| Update dialog | Prompt when a newer GitHub release is available | Later, Update Now | Current and latest versions, release notes | Any active app user | GitHub API and shared preferences; no Firestore |
| About App menu/update check | Display app version and manually check GitHub | Tap item to check for update | Installed version/build number | Active app user | GitHub API only |
| Deactivate-door confirmation dialog | Prevent accidental door deactivation | Cancel, Deactivate | Warning that the door will no longer be opened/closed | Fixed administrator | No direct write until Save/Update is submitted |
| Profile-edit dialog | Change the normal user name | Full name field, Save, Cancel | Badge ID, account status (read-only in dialog) | Active profile owner | `users/{uid}.name` |
| Firebase error / Profile error page | Explain startup or profile access failure | Logout | Firebase/profile error information | Context-dependent | Auth and `users/{uid}` |

### 2.4 Elements that exist but are not functional screens

- **Forgot Password:** UI button exists but has no `sendPasswordResetEmail` or other implementation.
- **Remember Me:** checkbox state exists but is not persisted and is not used by authentication setup.
- **App Settings:** profile menu item exists but has no tap implementation.
- **My Account:** profile menu item exists but has no tap implementation.
- **LoggedInPage:** implemented in `main.dart`, but normal `ProfileGate` routes to `AppShell` after setup and does not route to this page.

## 3. Normal Authenticated Active User Functions

A normal user is an authenticated Firebase account with an existing active `users/{uid}` document and (after setup) non-empty name and badge.

### Available

- Sign in with email/password.
- Complete initial name and Badge ID setup if profile fields are empty.
- View the Home dashboard and live opened-door list.
- Open Mall Doors and Hyper Doors lists.
- Scan QR codes with the camera; toggle flashlight if the device supports it.
- View door details for an active matching door.
- Open or close an active door.
- View own profile name, email, badge, active status, and app version.
- Edit only the `name` field through the Profile screen.
- Logout.
- Receive automatic GitHub update prompts once per 24-hour check interval.
- Manually check for an app update from About App.
- View Event Log only if the profile role is `leader` or `admin`, or if the fixed UID is the administrator. (The app navigation is role-driven; active Firestore rules also permit active users to read history directly.)
- Export event history from Event Log if the user can access that page.

### Cannot do

- Create or delete Firebase Authentication accounts through the app.
- Reset passwords through the app because Forgot Password is not implemented.
- Create, delete, or normally edit doors.
- Change Badge ID after setup through the normal Profile dialog.
- Change account active state or role through the app.
- Create user documents through the app.
- Access QR Generator unless the fixed administrator UID is used.
- Access Admin Management unless the fixed administrator UID is used.
- Delete door-history records or door-admin-audit records.
- Edit/delete a history record through Firestore rules.
- Change an unrelated door field during an OPEN/CLOSE operation.
- Open or close inactive doors.
- Open or close a door to a non-allowed status transition.

## 4. Administrator Functions

### Authorization

Administrator authorization is based on one fixed UID:

- `1g9B2LlXKuWwrvQggXg8IBW6qCD3`

This UID is independently enforced in:

- `lib/admin_config.dart`
- App navigation and page visibility
- QR Generator authorization
- Firestore rules

The administrator must also have an active profile (`users/{uid}.active == true`) for Firestore rule authorization.

### Door creation

The administrator can:

- Open Admin Management.
- Select **Add Door**.
- Enter Door ID, QR ID, location, zone, level, door group, Mall/Hyper type, and active state.
- Create the door only when QR ID, Door ID, location, zone and classification fields pass local validation.
- Create a closed, inactive/active door atomically with:
  - `doors/{qrId}`
  - `door_qr_index/{qrId}`
  - `door_admin_audit/{auditId}`

The transaction rejects a QR ID already present in `door_qr_index`.

### Door editing

The administrator can edit:

- QR ID
- Door ID
- Location
- Zone
- Location type (`mall` or `hyper`)
- Level
- Door Group
- Active state

QR ID changes move or update `door_qr_index`. A create/edit audit record is written. Status, last history ID, and import timestamp cannot be changed by the administrator’s metadata update; Firestore rules require these values to remain unchanged.

### Door activation/deactivation

- Active/inactive state is a switch in the editor.
- Deactivation of an existing door requires a confirmation dialog.
- The rules permit active-door updates for normal users only; inactive doors cannot be opened or closed.
- No separate permanent door-delete action exists in the app or rules.

### QR management

- QR Generator is administrator-only in UI.
- QR values are generated as encoded strings using `QrImageView` and print as PDF QR labels.
- Users can search by QR ID, Door ID, location or zone.
- Filters include All/Mall/Hyper and include/exclude inactive doors.
- Print All and Print Selected are implemented.
- PDF labels contain QR code, QR ID, Door ID and location.

### Audit history

- Administrative create/update operations write `door_admin_audit`.
- Audit records contain:
  - `admin_uid`
  - `timestamp`
  - `action` (`create_door` or `update_door`)
  - `door_id`
  - `qr_id`
  - `changed_fields`
- The audit collection is readable only by the fixed administrator.
- Audit records cannot be updated or deleted through rules.
- The app does **not** provide a dedicated audit-history screen. Audit records are written and Firestore-readable by rules, but not displayed in a UI screen.

### Administrator filters and summaries

- Total Doors
- Mall effective-count
- Hyper effective-count
- Inactive count
- Search by location/Door ID/QR ID
- Filter by effective location type
- Filter by level
- Filter by active/inactive status

## 5. Door Management System

### QR identification

- Each door has a Firestore document ID derived from `qr_id` by the administrator editor.
- A scanner lookup uses `doors/{rawQrValue}`.
- The app verifies:
  - the document exists;
  - the door is active;
  - `door.qrId == scanned QR ID`.
- `door_qr_index/{qrId}` is maintained for QR uniqueness, but normal scanning currently reads `doors/{qrId}` directly rather than using the index as the lookup source.

### OPEN and CLOSE operations

Opening/closing occurs in `DoorDetailsPage`:

1. The app reads the live door document.
2. It calculates the new status from the current status.
3. A Firestore transaction updates:
   - `doors/{documentId}.status`
   - `doors/{documentId}.last_history_id`
4. The same transaction creates `door_history/{generatedId}` with:
   - Door ID
   - QR ID
   - authenticated UID
   - profile name
   - profile Badge ID
   - previous status
   - new status
   - server timestamp

Only `closed -> opened` and `opened -> closed` are allowed. The app and rules reject a repeated/no-op status or inactive door.

### Status storage

The live status is stored in `doors.status` as `opened` or `closed`. The most recent event is linked through `doors.last_history_id`.

### Opened-door display

Active doors with `status == opened` are queried live and grouped using application-level effective classification:

- `MALL`
- `HYPER`

The list is sorted by location on category pages. The Home dashboard displays opener name and Malaysia date/time from `door_history`.

### Duplicate, invalid, and inactive QR handling

- Duplicate QR creation is prevented by checking `door_qr_index/{qrId}` in an administrator transaction.
- Firestore rules also require no existing QR index document on door creation.
- If the scanner finds no door, it shows “Door not found for QR ID”.
- If the door is inactive, it shows “This door is inactive”.
- If a document ID/`qr_id` mismatch occurs, it shows “QR ID mismatch”.
- Camera/detection errors are handled with a camera-unavailable UI.
- The scanner stops after detection and restarts after the Door Details screen closes.
- `_processing` prevents overlapping `_handleQr` calls during the same scan workflow.

## 6. Mall and Hyper Classification

### Verified totals

The latest available production read-only dry-run report records:

| Classification | Count | Evidence |
|---|---:|---|
| Total live doors in report | 131 | `production_hyper_dry_run_report.json` |
| Approved Hyper QR IDs | 28 | `door_model.dart` and `tools/hyper_doors.json` |
| Hyper effective doors | 28 | 28 approved QR IDs; report sourceRows = 28 |
| Mall effective doors | 103 | Live count 131 minus 28 approved Hyper IDs |
| Explicit missing Hyper source records | 0 | Production dry-run report `missing: []` |

These totals describe the report snapshot and should not be treated as a guaranteed real-time count without querying Firestore.

### Classification method

Classification is not based solely on the Firestore `location_type` field for UI display.

- `approvedHyperQrIds` contains the approved Hyper QR IDs.
- `effectiveLocationType` returns `hyper` if QR ID is in that set; otherwise it returns `mall`.
- `isMall` is implemented as “not in approved Hyper set”, so all non-approved QR IDs are Mall for app grouping.
- `location_type` is still stored and editable for administrator data; Firestore creation/updates require it to be `mall` or `hyper`.

### Filtering and display

- Home separates opened doors into MALL/HYPER effective groups.
- Mall Doors and Hyper Doors apply the effective classification after receiving active/opened doors.
- Admin and QR Generator screens use `effectiveLocationType` for type counts and filtering.
- The Mall and Hyper pages only show **active and opened** doors.

### Missing or unclassified records

- The 28 approved Hyper IDs are listed and no missing source rows were reported in the latest Hyper dry run.
- Because every QR not in the approved set becomes Mall in `effectiveLocationType`, the code does not expose a separate “unclassified” category.
- A real-time Firestore query would be required to report current active/inactive status and exact current status counts.

## 7. Event Log and History

### Recorded open event

A door opening records:

- `door_id`
- `qr_id`
- authenticated `user_uid`
- profile `user_name`
- profile `user_badge`
- `previous_status == closed`
- `new_status == opened`
- server timestamp

### Recorded close event

A door closing records:

- `door_id`
- `qr_id`
- authenticated `user_uid`
- profile `user_name`
- profile `user_badge`
- `previous_status == opened`
- `new_status == closed`
- server timestamp

### Display and time handling

- Event Log is ordered by Firestore timestamp descending.
- The app applies fixed Malaysia time by UTC conversion plus 8 hours.
- It displays door location (resolved from `doors/{qrId}`), previous-to-new status, user name, badge and date/time.
- Door Details displays the user and badge from the latest `door_history` record and labels it as Opened By or Closed By.

### Export

Event Log export provides:

- Date-to-date range
- All dates
- Latest 500 events

The current exported format is **CSV**, despite the internal function name `_exportExcel` and the UI tooltip wording “Excel / CSV.”

CSV columns are:

1. Location
2. Door ID
3. Date @ Time Opening
4. Opening By
5. Badge
6. Date @ Time Closing
7. Closing By
8. Badge

The export function converts open/close events into door cycles by matching opens to closes for the same QR ID. It excludes closing events that have no preceding open in the same exported sequence. Timestamps are converted to the Malaysia +8 display format.

- Android: writes to the Android Downloads collection using `ssc/downloads` native MethodChannel.
- Windows: writes to `%USERPROFILE%\Downloads`.
- macOS/Linux: writes to `$HOME/Downloads`.
- Other platforms: temporary directory fallback.

A legacy `buildEventHistoryXlsx` XLSX builder still exists in code, but the active export path calls `buildEventHistoryCsv` and writes `.csv` filenames.

## 8. Firebase and Security

### Firebase Authentication

Implemented:

- Email/password sign-in
- Authentication state stream
- Sign-out
- FirebaseAuth exception handling

Not implemented:

- New-account registration
- Password reset
- Email verification workflow
- Social login
- Remember-me persistence
- Account management/deletion

### Firestore collections

| Collection | Purpose |
|---|---|
| `users/{uid}` | Name, Badge ID, role, active state, creation timestamp |
| `doors/{qrId}` | Door identity, location, zone, type, level, group, status, active state, history/audit links |
| `door_history/{historyId}` | Immutable open/close event records |
| `door_qr_index/{qrId}` | QR uniqueness and mapping metadata |
| `door_admin_audit/{auditId}` | Administrator create/update audit records |

### Expected user profile structure

`UserProfile.fromFirestore` reads:

- `name`: string
- `badge`: string
- `role`: string
- `active`: bool
- `created_at`: optional Firestore Timestamp

### Security rule summary

- Users must be signed in.
- Authorization requires an existing active profile.
- A profile owner may read only their own user document.
- Normal active profiles may update only `name`, except initial setup may set both `name` and `badge` when both are absent/empty.
- Normal users cannot create/delete user documents or list the users collection.
- Active users may get/list active door records and history/QR index records.
- Door documents cannot be deleted through rules.
- Normal users may change only door `status` and `last_history_id` from closed/opened to the opposite state for active doors.
- Door history can be created only during a verified matching door transition and must match profile name, badge and UID.
- History updates/deletes are denied.
- QR index create/update/delete is administrator-only.
- Admin create/update requires the fixed administrator UID and active profile.
- Admin audit create is fixed-UID-only and required fields/action are validated.
- All other documents are denied by a catch-all rule.

### Audit logging

Open/close history is audit-like and protected against updates/deletes. Administrative create/update audit is separately stored and protected. The app has no dedicated UI for the audit collection.

### Security observations / weaknesses

- The administrator UID is public in both client source and rules. This is not a secret and prevents unauthorized UI/rules access only when a corresponding Firebase account is authenticated.
- The fixed UID is a strong coupling; UID rotation or additional administrators require code and rule changes.
- Event history read access is broader than app navigation: rules permit every active profile to read history, not only `leader`, `admin` or fixed administrator roles.
- QR index read access is granted to every active profile.
- The app profile `role` field is not used by Firestore for status/history authorization; active profile identity is the main normal-user condition.
- Profile setup and profile edits depend on rules and application checks; name is not constrained to a maximum length or robust format in rules.
- Firebase API values are client configuration, not private credentials, but they are present in `firebase_options.dart` as normal configuration.
- Android `REQUEST_INSTALL_PACKAGES` permission is declared; real-device policy and unknown-source authorization may require testing.

## 9. GitHub App Update System

### Repository connection

The app uses:

- Owner: `Diey-Fajri`
- Repository: `-ssc-door-openclose`
- Latest-release endpoint: GitHub `/releases/latest`

### Implemented behavior

- Fetch latest non-draft/non-prerelease release.
- Accept stable tag names matching `vMAJOR.MINOR.PATCH` or `MAJOR.MINOR.PATCH`.
- Find the first `.apk` asset.
- Read release notes from the GitHub `body` field.
- Compare semantic versions by major/minor/patch.
- Check automatically once per 24 hours per UID using SharedPreferences.
- Check manually from About App.
- Show current/latest version and release notes.
- Android: download to app temporary storage and call `OpenFilex` to open the APK installer.
- Windows: open APK asset URL in an external application/browser.
- Handle HTTP 403/429, 404, non-200, invalid JSON, invalid tags, missing APK assets, timeout and network exceptions.

### Android installation process

1. Download the APK with Dio to the app cache.
2. Call `OpenFilex.open` with MIME `application/vnd.android.package-archive`.
3. Android opens the package installer.
4. The app or installer prompts according to Android package-install permissions/settings.

### Features implemented versus not working/verified

- Latest-release parsing: **implemented**.
- Version comparison: **implemented**.
- APK asset detection: **implemented**.
- Automatic throttle/check: **implemented**.
- Manual check: **implemented**.
- Actual download: **implemented in code**.
- APK installation launch: **implemented in code**.
- GitHub release availability, APK asset naming and real-device installation: **NEEDS TESTING**.
- Windows behavior: external URL launch; **NEEDS TESTING**.

## 10. UI and Application Design

### Theme

Material 3 with a soft glassmorphism visual theme.

Primary colors:

- Text: `#253149`
- Muted: `#7D879B`
- Navy: `#6475A6`
- Navy dark: `#52638F`
- Blue: `#8AB4D8`
- Surface: `#F7F8FC`
- Opened green: `#4B9F8A`
- Closed orange: `#E49A78`
- Danger red: `#D96B79`
- Lavender: `#DDE1F8`
- Mint: `#DDF3EC`
- Pink: `#F7DFE8`
- Ice: `#E5EFFA`

The app uses translucent cards, blur filters, pastel gradients, curved glass backgrounds and rounded 16–24 px surfaces.

### Branding and launcher

- Android launcher label: `SSC DoorGuard`
- Android adaptive launcher icon is configured.
- Asset: `assets/images/ssc_doorguard_logo.png`
- `flutter_launcher_icons` generates Android icons; iOS icon generation is disabled.

### Splash screen

Android has a native launch theme:

- launch window background uses `@color/ic_launcher_background`;
- foreground launcher bitmap is centered.
- The launch theme is removed when Flutter draws its first frame.

No distinct Flutter splash package or animated/custom splash screen was found.

### Navigation

- `MaterialApp` with `AuthGate` as home.
- Authentication state determines Login or ProfileGate.
- Profile state determines setup, inactive/error state or AppShell.
- AppShell uses a bottom navigation bar and `IndexedStack`.
- Secondary screens use `Navigator.push` and modal bottom sheets/dialogs.

### Profile design

- Circular initial avatar
- Full name and email
- Edit profile dialog
- Read-only Badge ID and account status
- Optional Admin Mode menu
- Account, settings and About menu cards
- Logout action

### Other UI components

- `GlassBackground`
- `GlassCard`
- `EmptyState`
- `StatusBadge`
- QR scanner frame and torch control
- Timeline event cards
- Admin summary/action cards
- Home building/sky custom painter

## 11. Problems and Incomplete Features

Status labels follow the requested definitions.

| Feature / issue | Status | Verification |
|---|---|---|
| Firebase Authentication email/password sign-in | **COMPLETE** | Implemented; real credential test needed |
| Authentication state routing | **COMPLETE** | Implemented with AuthGate/ProfileGate |
| Initial user setup | **COMPLETE** | Implemented; rules restrict setup fields |
| Active-profile access gate | **COMPLETE** | Implemented client and rules |
| Home opened-door dashboard | **COMPLETE** | Live Firestore stream implemented |
| Mall/Hyper opened-door lists | **COMPLETE** | Effective QR classification implemented |
| QR camera scanning | **NEEDS TESTING** | Mobile scanner code implemented, camera/device permissions need real-device verification |
| Torch toggle | **NEEDS TESTING** | Implemented with scanner state; hardware support varies |
| OPEN/CLOSE transactions | **COMPLETE** | Implemented transaction and rules; real device test still recommended |
| Door Details live status/history | **COMPLETE** | Implemented live streams |
| Event Log display | **COMPLETE** | Implemented for authorized navigation roles |
| Event Log CSV export | **COMPLETE** | Implemented CSV export; currently active despite Excel wording |
| XLSX builder | **PARTIALLY IMPLEMENTED** | Builder remains but active app path exports CSV |
| Android CSV native download | **NEEDS TESTING** | Native channel implemented; MediaStore behavior needs Android testing |
| Windows CSV download | **NEEDS TESTING** | Downloads-directory behavior is implemented; verification still needed |
| Administrator door dashboard | **COMPLETE** | Implemented fixed-UID UI |
| Door creation/edit | **COMPLETE** | Implemented transactions and rule validation |
| Door deactivation | **COMPLETE** | Switch/confirmation and Firestore active field implemented |
| Door deletion | **NOT IMPLEMENTED** | No delete UI and rules deny normal door deletion |
| QR PDF generator | **COMPLETE** | Implemented PDF generation/print workflow |
| Dedicated audit-history UI | **NOT IMPLEMENTED** | Audit collection exists; no app screen displays it |
| Profile name editing | **COMPLETE** | Implemented and rule-limited to name |
| Badge-ID editing after setup | **NOT IMPLEMENTED** | Profile dialog is read-only for badge; setup can initially set it |
| Forgot Password | **NOT IMPLEMENTED** | Button has an empty callback |
| Remember Me | **PARTIALLY IMPLEMENTED** | Checkbox changes state but is not persisted or used |
| App Settings | **NOT IMPLEMENTED** | Menu item has no action |
| My Account | **NOT IMPLEMENTED** | Menu item has no action |
| Public account registration | **NOT IMPLEMENTED** | No registration UI or user-document creation rule |
| GitHub latest-release check | **COMPLETE** | Implemented with robust parsing/error handling |
| APK download and installer launch | **NEEDS TESTING** | Code is present; requires release APK, Android permission and real-device test |
| Windows update handling | **NEEDS TESTING** | External browser/URL launch only |
| Android release signing | **PARTIALLY IMPLEMENTED** | External signing properties are supported, but absence falls back to debug signing |
| iOS/macOS/Linux support | **NOT IMPLEMENTED** | Firebase options do not support these platforms |
| Web support | **NOT IMPLEMENTED** | Firebase options explicitly throw unsupported on web |
| Launcher/splash branding | **COMPLETE** | Android launcher and native launch theme are configured |
| Event display text encoding | **NEEDS TESTING** | Source contains visible `â†’` text in at least one status-transition display string, which may indicate encoding/mojibake rather than an intended arrow |
| Login “v1.0.0” text | **PARTIALLY IMPLEMENTED** | Static version display may become stale; About App reads PackageInfo dynamically |
| README documentation | **PARTIALLY IMPLEMENTED** | README remains a generic Flutter starter template, not project documentation |

## 12. Source and Configuration Verification Notes

Key verified files:

- `pubspec.yaml`
- `lib/main.dart`
- `lib/app_screens.dart`
- `lib/door_screens.dart`
- `lib/admin_screens.dart`
- `lib/qr_generator_screens.dart`
- `lib/door_model.dart`
- `lib/user_profile.dart`
- `lib/admin_config.dart`
- `lib/app_update.dart`
- `lib/event_history_report.dart`
- `lib/app_theme.dart`
- `lib/firebase_options.dart`
- `firestore.rules`
- `firebase.json`
- `android/app/build.gradle.kts`
- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/kotlin/com/example/ssc_door_openclose/MainActivity.kt`
- Android resources and launcher configuration

Live-door classification totals above are based on the latest available read-only production/dry-run reports in the workspace, not an on-demand Firestore query. No live data was read or changed during this inventory task.
