import 'package:cloud_firestore/cloud_firestore.dart';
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

  test('supports ordinary versions, build metadata and v prefixes', () {
    expect(compareSemanticVersions('v1.0.1', '1.0.1'), 0);
    expect(compareSemanticVersions('1.0.1+2', '1.0.1+1'), 0);
    expect(compareSemanticVersions('V1.0.1+2', '1.0.1'), 0);
    expect(parseStableReleaseVersion('v1.0.1+2'), '1.0.1');
  });

  test('supports different version component counts', () {
    expect(compareSemanticVersions('1', '1.0.0'), 0);
    expect(compareSemanticVersions('1.0.1', '1.0'), greaterThan(0));
    expect(compareSemanticVersions('1.0.0.1', '1.0.0'), greaterThan(0));
  });

  test('compares prerelease versions according to SemVer rules', () {
    expect(compareSemanticVersions('1.0.0-alpha', '1.0.0'), lessThan(0));
    expect(
      compareSemanticVersions('1.0.0-alpha.1', '1.0.0-alpha'),
      greaterThan(0),
    );
    expect(
      compareSemanticVersions('1.0.0-alpha.beta', '1.0.0-alpha.1'),
      greaterThan(0),
    );
    expect(
      compareSemanticVersions('1.0.0-beta.11', '1.0.0-beta.2'),
      greaterThan(0),
    );
    expect(compareSemanticVersions('1.0.0-rc.1+2', '1.0.0-rc.1'), 0);
  });

  test('rejects invalid core, build metadata and prerelease identifiers', () {
    expect(
      () => compareSemanticVersions('01.0.0', '1.0.0'),
      throwsFormatException,
    );
    expect(
      () => compareSemanticVersions('1.0.0+', '1.0.0'),
      throwsFormatException,
    );
    expect(
      () => compareSemanticVersions('1.0.0-alpha..1', '1.0.0'),
      throwsFormatException,
    );
    expect(
      () => compareSemanticVersions('1.0.0-01', '1.0.0'),
      throwsFormatException,
    );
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

  test('uses the fixed app_updates/current document path', () {
    expect(appUpdatesCollection, 'app_updates');
    expect(appUpdatesDocument, 'current');
    expect(appUpdatesDocumentPath, 'app_updates/current');
  });

  test('maps all Firestore update fields exactly', () {
    final timestamp = Timestamp.fromDate(DateTime.utc(2026, 12, 12));
    final update = mapAppUpdateDocument(<String, dynamic>{
      'latestVersion': '1.0.1',
      'releaseNotes': 'SSC DoorGuard v1.0.1',
      'apkUrl':
          'https://github.com/Diey-Fajri/-ssc-door-openclose/releases/download/v1.0.1/app-release.apk',
      'windowsUrl':
          'https://github.com/Diey-Fajri/-ssc-door-openclose/releases/download/v1.0.1/app-release.exe',
      'forceUpdate': false,
      'minimumVersion': '1.0.0',
      'updatedAt': timestamp,
    });

    expect(update.latestVersion, '1.0.1');
    expect(update.releaseNotes, 'SSC DoorGuard v1.0.1');
    expect(update.apkUrl, startsWith('https://'));
    expect(update.windowsUrl, startsWith('https://'));
    expect(update.forceUpdate, isFalse);
    expect(update.minimumVersion, '1.0.0');
    expect(update.updatedAt, timestamp.toDate());
  });

  test('handles missing and invalid Firestore update documents', () {
    expect(
      () => mapAppUpdateDocument(null),
      throwsA(isA<AppUpdateException>()),
    );
    expect(
      () => mapAppUpdateDocument(<String, dynamic>{
        'latestVersion': '1.0.1',
        'releaseNotes': 'Fix',
        'apkUrl': 'http://example.com/app.apk',
        'forceUpdate': false,
        'minimumVersion': '',
        'updatedAt': Timestamp.now(),
      }),
      throwsA(isA<AppUpdateException>()),
    );
    expect(
      () => mapAppUpdateDocument(<String, dynamic>{
        'latestVersion': 'not-a-version',
        'releaseNotes': 'Fix',
        'apkUrl': 'https://example.com/app.apk',
        'forceUpdate': false,
        'minimumVersion': '',
        'updatedAt': Timestamp.now(),
      }),
      throwsA(isA<AppUpdateException>()),
    );
  });

  test('distinguishes optional and forced Firestore updates', () {
    const optional = AppUpdateInfo(
      latestVersion: '1.0.1',
      apkUrl: 'https://example.com/app.apk',
      releaseNotes: 'Optional fix',
    );
    expect(requiresForcedVersionUpdate('1.0.0', optional), isFalse);

    const forced = AppUpdateInfo(
      latestVersion: '1.0.1',
      apkUrl: 'https://example.com/app.apk',
      releaseNotes: 'Required fix',
      forceUpdate: true,
    );
    expect(requiresForcedVersionUpdate('1.0.0', forced), isTrue);
  });

  test('enforces minimumVersion by semantic version', () {
    const minimum = AppUpdateInfo(
      latestVersion: '1.1.0',
      apkUrl: 'https://example.com/app.apk',
      releaseNotes: 'Required minimum',
      minimumVersion: '1.0.5',
    );
    expect(requiresMinimumVersionUpdate('1.0.4', minimum), isTrue);
    expect(requiresMinimumVersionUpdate('1.0.5', minimum), isFalse);
  });

  test('Android APK update errors identify stage and HTTP status', () {
    const error = AndroidApkUpdateException(
      'Download',
      'GitHub did not return an APK.',
      statusCode: 404,
    );

    expect(
      error.toString(),
      'Download failed (HTTP 404): GitHub did not return an APK.',
    );
  });
}
