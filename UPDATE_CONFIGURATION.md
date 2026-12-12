# Centralized Update Configuration

## Firebase Remote Config Parameters

Configure these parameters in Firebase Console -> Remote Config:

| Parameter | Type | Purpose |
|---|---|---|
| `latest_version` | String | Display version such as `1.0.1` |
| `latest_build_number` | Number | Increasing Android build number |
| `minimum_supported_build` | Number | Oldest build allowed to continue |
| `release_notes` | String | Update notes shown in the app |
| `android_download_url` | String | GitHub Release `.apk` URL |
| `windows_download_url` | String | GitHub Release Windows installer URL |
| `release_date` | String | ISO-8601 release date |
| `force_update` | Boolean | Requires immediate update |

Defaults are also installed in `initializeAppUpdateRemoteConfig()`.

## GitHub Actions

The workflow `.github/workflows/publish-firebase-update.yml` runs after a stable GitHub Release is published.

It validates the `vMAJOR.MINOR.PATCH` tag, reads the build number from `pubspec.yaml`, finds the APK and optional Windows installer asset, and publishes all metadata to Firebase Remote Config.

## Required Secrets

- `FIREBASE_SERVICE_ACCOUNT_JSON`: service account JSON for the Firebase project. Store only as a GitHub encrypted secret.
- `FIREBASE_PROJECT_ID`: Firebase project ID, such as `ssc-door-openclose`.

Optional repository variable:

- `FORCE_UPDATE`: `true` or `false`.

Never commit service account credentials or private keys.

## Publishing a Release

1. Increase `version` in `pubspec.yaml`, for example `1.0.1+2`.
2. Build APK and Windows installer assets.
3. Create a stable GitHub Release tagged `v1.0.1`.
4. Upload the APK and optional Windows installer.
5. Publish the release.
6. Confirm the workflow successfully writes Remote Config parameters.
