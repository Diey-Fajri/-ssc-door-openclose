# GitHub Releases Update Configuration

The app checks:

`https://api.github.com/repos/Diey-Fajri/-ssc-door-openclose/releases/latest`

No separate `update-config.json` is required.

## Release requirements
- Stable release marked Latest.
- Tag in `vMAJOR.MINOR.PATCH` format.
- Release notes in the GitHub release body.
- One `.apk` asset attached.

The app ignores drafts and prereleases, validates the tag, finds the APK asset, compares semantic versions, and handles network/API errors or missing assets safely.
