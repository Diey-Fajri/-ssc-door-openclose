# GitHub Releases Release Guide

## Repository
- Repository: `Diey-Fajri/-ssc-door-openclose`
- Releases page: `https://github.com/Diey-Fajri/-ssc-door-openclose/releases`
- Stable API: `https://api.github.com/repos/Diey-Fajri/-ssc-door-openclose/releases/latest`

## Release naming
- Tag: `v1.0.1`
- Release title: `SSC Door OpenClose v1.0.1`
- APK asset: `app-release.apk`
- Keep releases stable: do not mark as draft or prerelease.

## Publish a new version
1. Update `pubspec.yaml`:
   `version: 1.0.1+2`
2. Run `flutter analyze`.
3. Run `flutter test`.
4. Build: `flutter build apk --release`.
5. Create and push the tag:
   `git tag v1.0.1`
   `git push origin v1.0.1`
6. Open the GitHub Releases page.
7. Create a release from `v1.0.1`.
8. Set it as the Latest stable release.
9. Attach `build/app/outputs/flutter-apk/app-release.apk`.
10. Add release notes and publish.

## App detection
The app calls GitHub `/releases/latest`, ignores draft/prerelease releases, validates `vX.Y.Z` tags, finds the first `.apk` asset, compares semantic versions, and opens Update Now/Later options.

## Android installation
Update Now downloads the APK and opens Android's package installer. Android asks the user for install confirmation. Unknown-source permission must be enabled for the app only if Android requires it.

Do not publish automatically. Do not commit the `.jks`, passwords or signing properties.
