# Centralized Update System Migration Plan

## Audit Findings

- Firebase Core and Firebase options are initialized once in `lib/main.dart`.
- The app currently obtains updates directly from GitHub's `/releases/latest` API.
- Update checking is duplicated in `AppShell` and `_AboutAppMenu` in `lib/app_screens.dart`.
- Android updates use Dio download and `OpenFilex.open` against GitHub `.apk` URLs.
- Desktop update handling currently launches the URL on non-Android platforms.
- `pubspec.yaml` is `1.0.0+1`; Android `versionCode` and `versionName` are derived by Flutter.
- Windows builds use CMake and currently have no configured installer workflow in `.github/workflows`.
- `package_info_plus`, `dio`, `open_filex`, `shared_preferences`, `url_launcher`, and `path_provider` already exist.
- Firebase Remote Config is not currently used.

## Implementation Stages

1. Add `firebase_remote_config` and replace direct GitHub update lookup with Remote Config.
2. Extend `AppUpdateInfo` to contain version/build/download/release metadata and platform validation.
3. Add a dedicated `AppUpdateService` for Remote Config fetch, build comparison, Android APK download/install, and Windows installer download.
4. Keep UI dialogs in `AppShell` and Profile About menu, but remove duplicate update request logic.
5. Preserve forced-update semantics: `latest_build_number > installed build` and `minimum_supported_build > installed build`.
6. Repeated startup notifications will use one `SharedPreferences` key for the latest notified build.
7. Add GitHub Actions workflow that publishes Remote Config after assets are available.
8. Document secrets and required repository variables.
9. Add unit tests for build parsing, URL validation, forced update, and stale notification behavior.
10. Run analyze, tests, Android release build, and Windows release build.

## Firebase Remote Config Contract

- `latest_version`: display version, for example `1.0.1`
- `latest_build_number`: integer Android/Windows build number
- `minimum_supported_build`: integer minimum allowed build
- `release_notes`: plain text or short Markdown-like text
- `android_download_url`: direct GitHub Release `.apk` browser download URL
- `windows_download_url`: direct GitHub Release `.exe` or `.msix` browser download URL
- `release_date`: ISO-8601 string
- `force_update`: boolean

## GitHub Actions Design

A release workflow will accept a published release event. It will validate the stable tag and asset names, read `pubspec.yaml`, locate APK and Windows installer assets, and publish parameters through the Firebase Management API or Firebase CLI service account credentials.

No private credentials will be committed. The workflow requires a repository secret containing the Firebase service account JSON, and uses the existing Firebase project ID.

## Security Constraints

- Remote Config is the only update metadata source.
- GitHub browser download URLs are the installer sources.
- Client code contains no service account credentials.
- Firebase Firestore rules and app data are not changed.
- Authentication, navigation, and door operations are not changed.
