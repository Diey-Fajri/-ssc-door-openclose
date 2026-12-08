# SSC Door OpenClose Release Guide

## Production details
- Application ID: `com.example.ssc_door_openclose`
- Firebase project: `ssc-door-openclose`
- Current version: `1.0.0+1`
- Release signing: private keystore outside the Git repository

## One-time signing setup
The private keystore is stored outside the repository at:

`%USERPROFILE%\.ssc_door_openclose\ssc-door-openclose-release.jks`

Signing properties are stored at:

`%USERPROFILE%\.ssc_door_openclose\release-signing.properties`

Never commit the `.jks`, `.keystore`, passwords, or `release-signing.properties`.

## Release workflow
1. Update code and version in `pubspec.yaml`.
2. Run `flutter analyze`.
3. Run `flutter test`.
4. Run `flutter clean`.
5. Run `flutter pub get`.
6. Run `flutter build apk --release`.
7. Upload the APK from `build/app/outputs/flutter-apk/app-release.apk`.
8. Update `update-config.json` with the new version, version code, APK URL, notes, and mandatory status.
9. Commit and push `update-config.json` only as part of release metadata.

## First installation
Enable installation from unknown sources for the trusted device, then install the signed APK. Existing signed-in accounts, Firestore data, doors, and Event Log history remain untouched.

## Future updates
The app checks `update-config.json` from GitHub. Use a higher `latestVersionCode` and a valid APK URL for every release.
