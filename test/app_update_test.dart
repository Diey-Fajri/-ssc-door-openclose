import 'package:flutter_test/flutter_test.dart';
import 'package:ssc_door_openclose/app_update.dart';

void main() {
  test('accepts stable semantic release tags', () {
    expect(parseStableReleaseVersion('v1.0.0'), '1.0.0');
    expect(parseStableReleaseVersion('v1.2.3'), '1.2.3');
  });

  test('rejects prerelease and invalid release tags', () {
    expect(parseStableReleaseVersion('v1.0.0-beta'), isNull);
    expect(parseStableReleaseVersion('release-1'), isNull);
  });

  test('compares semantic versions without downgrade', () {
    expect(compareSemanticVersions('1.0.1', '1.0.0'), greaterThan(0));
    expect(compareSemanticVersions('1.0.0', '1.0.1'), lessThan(0));
  });

  test('detects a newer release', () {
    const update = AppUpdateInfo(
      latestVersion: '1.0.1',
      apkUrl: 'https://example.com/app.apk',
      releaseNotes: 'Fix',
    );
    expect(hasNewerVersion('1.0.0', update), isTrue);
    expect(hasNewerVersion('1.0.1', update), isFalse);
  });

  test('uses build numbers instead of version strings', () {
    const update = AppUpdateInfo(
      latestVersion: '1.0.1',
      latestBuildNumber: 2,
      minimumSupportedBuild: 1,
      apkUrl: 'https://github.com/example/app.apk',
      releaseNotes: 'Fix',
    );
    expect(hasNewerBuild(1, update), isTrue);
    expect(hasNewerBuild(2, update), isFalse);
  });

  test('detects forced update from flag or minimum build', () {
    const flagged = AppUpdateInfo(
      latestVersion: '1.0.1',
      latestBuildNumber: 2,
      apkUrl: 'https://github.com/example/app.apk',
      releaseNotes: 'Fix',
      forceUpdate: true,
    );
    expect(requiresForcedUpdate(1, flagged), isTrue);

    const minimum = AppUpdateInfo(
      latestVersion: '1.0.1',
      latestBuildNumber: 3,
      minimumSupportedBuild: 2,
      apkUrl: 'https://github.com/example/app.apk',
      releaseNotes: 'Fix',
    );
    expect(requiresForcedUpdate(1, minimum), isTrue);
    expect(requiresForcedUpdate(2, minimum), isFalse);
  });

  test('validates update download URLs', () {
    expect(
      isValidUpdateDownloadUrl(
        'https://github.com/user/repo/releases/download/v1/app.apk',
      ),
      isTrue,
    );
    expect(isValidUpdateDownloadUrl('http://github.com/app.apk'), isFalse);
    expect(isValidUpdateDownloadUrl('not a url'), isFalse);
  });
}
