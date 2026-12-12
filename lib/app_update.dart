import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

const githubOwner = 'Diey-Fajri';
const githubRepository = '-ssc-door-openclose';

class AppUpdateException implements Exception {
  const AppUpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.apkUrl,
    required this.releaseNotes,
    this.latestBuildNumber = 0,
    this.minimumSupportedBuild = 0,
    this.windowsUrl = '',
    this.releaseDate = '',
    this.forceUpdate = false,
  });

  final String latestVersion;
  final String apkUrl;
  final String releaseNotes;
  final int latestBuildNumber;
  final int minimumSupportedBuild;
  final String windowsUrl;
  final String releaseDate;
  final bool forceUpdate;
}

String? parseStableReleaseVersion(String tagName) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(tagName.trim());
  if (match == null) return null;
  return '${match.group(1)}.${match.group(2)}.${match.group(3)}';
}

int compareSemanticVersions(String left, String right) {
  final leftParts = left.split('.').map(int.parse).toList();
  final rightParts = right.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final difference = leftParts[i].compareTo(rightParts[i]);
    if (difference != 0) return difference;
  }
  return 0;
}

Future<void> initializeAppUpdateRemoteConfig() async {
  final remoteConfig = FirebaseRemoteConfig.instance;
  await remoteConfig.setConfigSettings(
    RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 15),
      minimumFetchInterval: const Duration(hours: 1),
    ),
  );
  await remoteConfig.setDefaults(const <String, dynamic>{
    'latest_version': '1.0.0',
    'latest_build_number': 1,
    'minimum_supported_build': 1,
    'release_notes': '',
    'android_download_url': '',
    'windows_download_url': '',
    'release_date': '',
    'force_update': false,
  });
}

Future<AppUpdateInfo?> fetchAppUpdate() async {
  try {
    final remoteConfig = FirebaseRemoteConfig.instance;
    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 15),
        minimumFetchInterval: Duration.zero,
      ),
    );
    await remoteConfig.fetchAndActivate();

    final latestVersion = remoteConfig.getString('latest_version').trim();
    final latestBuild = remoteConfig.getInt('latest_build_number');
    final minimumBuild = remoteConfig.getInt('minimum_supported_build');
    final releaseNotes = remoteConfig.getString('release_notes').trim();
    final androidUrl = remoteConfig.getString('android_download_url').trim();
    final windowsUrl = remoteConfig.getString('windows_download_url').trim();
    final releaseDate = remoteConfig.getString('release_date').trim();
    final forceUpdate = remoteConfig.getBool('force_update');

    if (latestVersion.isEmpty || latestBuild <= 0) {
      throw const AppUpdateException('Firebase update metadata is incomplete.');
    }

    if (androidUrl.isNotEmpty && !isValidUpdateDownloadUrl(androidUrl)) {
      throw const AppUpdateException('The Android download URL is invalid.');
    }
    if (windowsUrl.isNotEmpty && !isValidUpdateDownloadUrl(windowsUrl)) {
      throw const AppUpdateException('The Windows download URL is invalid.');
    }

    return AppUpdateInfo(
      latestVersion: latestVersion,
      latestBuildNumber: latestBuild,
      minimumSupportedBuild: minimumBuild,
      apkUrl: androidUrl,
      windowsUrl: windowsUrl,
      releaseNotes: releaseNotes,
      releaseDate: releaseDate,
      forceUpdate: forceUpdate,
    );
  } on AppUpdateException {
    rethrow;
  } on FirebaseException catch (error) {
    throw AppUpdateException(
      'Unable to fetch update metadata: ${error.message ?? error.code}',
    );
  } catch (_) {
    throw const AppUpdateException('Unable to fetch update metadata.');
  }
}

bool isValidUpdateDownloadUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

bool hasNewerBuild(int currentBuild, AppUpdateInfo update) {
  return update.latestBuildNumber > currentBuild;
}

bool requiresForcedUpdate(int currentBuild, AppUpdateInfo update) {
  return update.forceUpdate ||
      (update.minimumSupportedBuild > 0 &&
          update.minimumSupportedBuild > currentBuild);
}

bool hasNewerVersion(String currentVersion, AppUpdateInfo update) {
  return compareSemanticVersions(update.latestVersion, currentVersion) > 0;
}
