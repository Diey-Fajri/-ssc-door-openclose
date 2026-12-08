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
}
