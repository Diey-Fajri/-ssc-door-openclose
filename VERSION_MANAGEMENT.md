# Version Management

Use `version: MAJOR.MINOR.PATCH+VERSIONCODE`.

Examples:
- `1.0.0+1` and tag `v1.0.0`
- `1.0.1+2` and tag `v1.0.1`
- `1.1.0+3` and tag `v1.1.0`
- `2.0.0+4` and tag `v2.0.0`

Every Android release must use a higher versionCode. Never reuse or lower a versionCode.

The app reads the stable GitHub Release marked Latest. It ignores drafts and prereleases, validates `vMAJOR.MINOR.PATCH`, requires an APK asset, compares semantic versions, and never downgrades automatically.
