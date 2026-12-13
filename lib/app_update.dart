import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

const githubOwner = 'Diey-Fajri';
const githubRepository = '-ssc-door-openclose';

const appUpdatesCollection = 'app_updates';
const appUpdatesDocument = 'current';
const appUpdatesDocumentPath = 'app_updates/current';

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
    this.forceUpdate = false,
    this.minimumVersion = '',
    this.updatedAt,
    this.latestBuildNumber = 0,
    this.minimumSupportedBuild = 0,
    this.windowsUrl = '',
    this.releaseDate = '',
  });

  final String latestVersion;
  final String apkUrl;
  final String releaseNotes;
  final bool forceUpdate;
  final String minimumVersion;
  final DateTime? updatedAt;

  // Kept for existing Windows and legacy UI compatibility.
  final int latestBuildNumber;
  final int minimumSupportedBuild;
  final String windowsUrl;
  final String releaseDate;
}

String? parseStableReleaseVersion(String tagName) {
  var normalized = tagName.trim().replaceFirst(
    RegExp(r'^v', caseSensitive: false),
    '',
  );
  if (normalized.isEmpty) return null;

  final metadataIndex = normalized.indexOf('+');
  if (metadataIndex >= 0) {
    final metadata = normalized.substring(metadataIndex + 1);
    if (metadata.isEmpty ||
        metadata
            .split('.')
            .any(
              (identifier) =>
                  identifier.isEmpty ||
                  !RegExp(r'^[0-9A-Za-z-]+$').hasMatch(identifier),
            )) {
      return null;
    }
    normalized = normalized.substring(0, metadataIndex);
  }

  if (normalized.contains('-')) return null;
  final coreParts = normalized.split('.');
  if (coreParts.isEmpty ||
      coreParts.any(
        (part) =>
            part.isEmpty ||
            !RegExp(r'^\d+$').hasMatch(part) ||
            (part.length > 1 && part.startsWith('0')),
      )) {
    return null;
  }
  return normalized;
}

class _ComparableVersion {
  const _ComparableVersion(this.core, this.prerelease);

  final List<int> core;
  final List<String> prerelease;
}

_ComparableVersion _parseComparableVersion(String version) {
  var normalized = version.trim().replaceFirst(
    RegExp(r'^v', caseSensitive: false),
    '',
  );
  if (normalized.isEmpty) {
    throw const FormatException('Invalid semantic version');
  }

  final metadataIndex = normalized.indexOf('+');
  if (metadataIndex >= 0) {
    final metadata = normalized.substring(metadataIndex + 1);
    if (metadata.isEmpty ||
        metadata
            .split('.')
            .any(
              (identifier) =>
                  identifier.isEmpty ||
                  !RegExp(r'^[0-9A-Za-z-]+$').hasMatch(identifier),
            )) {
      throw const FormatException('Invalid semantic version');
    }
    normalized = normalized.substring(0, metadataIndex);
  }

  final prereleaseIndex = normalized.indexOf('-');
  final String coreText;
  final String prereleaseText;
  if (prereleaseIndex >= 0) {
    coreText = normalized.substring(0, prereleaseIndex);
    prereleaseText = normalized.substring(prereleaseIndex + 1);
  } else {
    coreText = normalized;
    prereleaseText = '';
  }

  if (coreText.isEmpty) {
    throw const FormatException('Invalid semantic version');
  }

  final coreParts = coreText.split('.');
  if (coreParts.isEmpty ||
      coreParts.any(
        (part) =>
            part.isEmpty ||
            !RegExp(r'^\d+$').hasMatch(part) ||
            (part.length > 1 && part.startsWith('0')),
      )) {
    throw const FormatException('Invalid semantic version');
  }

  final core = coreParts.map(int.parse).toList();
  while (core.length < 3) {
    core.add(0);
  }

  final prerelease = prereleaseText.isEmpty
      ? <String>[]
      : prereleaseText.split('.');
  for (final identifier in prerelease) {
    if (identifier.isEmpty ||
        !RegExp(r'^[0-9A-Za-z-]+$').hasMatch(identifier) ||
        (identifier.length > 1 &&
            RegExp(r'^\d+$').hasMatch(identifier) &&
            identifier.startsWith('0'))) {
      throw const FormatException('Invalid semantic version');
    }
  }

  return _ComparableVersion(core, prerelease);
}

int compareSemanticVersions(String left, String right) {
  final leftVersion = _parseComparableVersion(left);
  final rightVersion = _parseComparableVersion(right);

  final length = leftVersion.core.length > rightVersion.core.length
      ? leftVersion.core.length
      : rightVersion.core.length;
  for (var i = 0; i < length; i++) {
    final leftPart = i < leftVersion.core.length ? leftVersion.core[i] : 0;
    final rightPart = i < rightVersion.core.length ? rightVersion.core[i] : 0;
    final difference = leftPart.compareTo(rightPart);
    if (difference != 0) return difference;
  }

  if (leftVersion.prerelease.isEmpty && rightVersion.prerelease.isEmpty)
    return 0;
  if (leftVersion.prerelease.isEmpty) return 1;
  if (rightVersion.prerelease.isEmpty) return -1;

  final prereleaseLength =
      leftVersion.prerelease.length > rightVersion.prerelease.length
      ? leftVersion.prerelease.length
      : rightVersion.prerelease.length;
  for (var i = 0; i < prereleaseLength; i++) {
    if (i >= leftVersion.prerelease.length) return -1;
    if (i >= rightVersion.prerelease.length) return 1;

    final leftIdentifier = leftVersion.prerelease[i];
    final rightIdentifier = rightVersion.prerelease[i];
    final leftNumeric = int.tryParse(leftIdentifier);
    final rightNumeric = int.tryParse(rightIdentifier);

    if (leftNumeric != null && rightNumeric != null) {
      final difference = leftNumeric.compareTo(rightNumeric);
      if (difference != 0) return difference;
    } else if (leftNumeric != null) {
      return -1;
    } else if (rightNumeric != null) {
      return 1;
    } else {
      final difference = leftIdentifier.compareTo(rightIdentifier);
      if (difference != 0) return difference;
    }
  }
  return 0;
}

AppUpdateInfo mapAppUpdateDocument(Map<String, dynamic>? data) {
  if (data == null) {
    throw const AppUpdateException('Update metadata document is missing.');
  }

  final latestVersion = data['latestVersion'];
  final releaseNotes = data['releaseNotes'];
  final apkUrl = data['apkUrl'];
  final forceUpdate = data['forceUpdate'];
  final minimumVersion = data['minimumVersion'];
  final updatedAt = data['updatedAt'];
  final windowsUrl = data['windowsUrl'];

  if (latestVersion is! String || latestVersion.trim().isEmpty) {
    throw const AppUpdateException('Firebase update metadata is incomplete.');
  }
  if (releaseNotes is! String) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }
  if (apkUrl is! String) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }
  if (forceUpdate is! bool) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }
  if (minimumVersion is! String) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }
  if (updatedAt is! Timestamp) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }

  final normalizedLatest = latestVersion.trim();
  try {
    _parseComparableVersion(normalizedLatest);
  } on FormatException {
    throw const AppUpdateException('The latest version is invalid.');
  }

  final normalizedMinimum = minimumVersion.trim();
  if (normalizedMinimum.isNotEmpty) {
    try {
      _parseComparableVersion(normalizedMinimum);
    } on FormatException {
      throw const AppUpdateException('The minimum version is invalid.');
    }
  }

  final normalizedUrl = apkUrl.trim();
  if (normalizedUrl.isEmpty || !isValidUpdateDownloadUrl(normalizedUrl)) {
    throw const AppUpdateException('The Android download URL is invalid.');
  }

  if (windowsUrl != null && windowsUrl is! String) {
    throw const AppUpdateException('Firebase update metadata is invalid.');
  }

  final normalizedWindowsUrl = windowsUrl is String ? windowsUrl.trim() : '';
  if (normalizedWindowsUrl.isNotEmpty &&
      !isValidUpdateDownloadUrl(normalizedWindowsUrl)) {
    throw const AppUpdateException('The Windows download URL is invalid.');
  }

  return AppUpdateInfo(
    latestVersion: normalizedLatest,
    releaseNotes: releaseNotes.trim(),
    apkUrl: normalizedUrl,
    forceUpdate: forceUpdate,
    minimumVersion: normalizedMinimum,
    updatedAt: updatedAt.toDate(),
    windowsUrl: normalizedWindowsUrl,
  );
}

Future<AppUpdateInfo?> fetchAppUpdate() async {
  try {
    final snapshot = await FirebaseFirestore.instance
        .collection(appUpdatesCollection)
        .doc(appUpdatesDocument)
        .get();
    if (!snapshot.exists) {
      return null;
    }
    return mapAppUpdateDocument(snapshot.data());
  } on AppUpdateException {
    rethrow;
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      throw const AppUpdateException(
        'Update metadata permission denied. Please update Firestore rules.',
      );
    }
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
  try {
    return compareSemanticVersions(update.latestVersion, currentVersion) > 0;
  } on FormatException {
    return false;
  }
}

bool requiresMinimumVersionUpdate(String currentVersion, AppUpdateInfo update) {
  if (update.minimumVersion.isEmpty) return false;
  try {
    return compareSemanticVersions(update.minimumVersion, currentVersion) > 0;
  } on FormatException {
    return false;
  }
}

bool requiresForcedVersionUpdate(String currentVersion, AppUpdateInfo update) {
  return update.forceUpdate ||
      requiresMinimumVersionUpdate(currentVersion, update);
}

Future<bool> validateDownloadedApkFile(String path) async {
  try {
    final file = File(path);
    if (!path.toLowerCase().endsWith('.apk') || !await file.exists()) {
      return false;
    }
    final length = await file.length();
    if (length < 128) return false;

    final handle = await file.open(mode: FileMode.read);
    final signature = await handle.read(4);
    await handle.close();
    return signature.length == 4 &&
        signature[0] == 0x50 &&
        signature[1] == 0x4b;
  } catch (_) {
    return false;
  }
}

class AndroidApkUpdateException implements Exception {
  const AndroidApkUpdateException(this.stage, this.message, {this.statusCode});

  final String stage;
  final String message;
  final int? statusCode;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' (HTTP $statusCode)';
    return '$stage failed$status: $message';
  }
}

Future<void> downloadAndOpenAndroidApk(AppUpdateInfo update) async {
  if (!isValidUpdateDownloadUrl(update.apkUrl)) {
    throw const AndroidApkUpdateException(
      'Download',
      'The APK download URL in app_updates/current is invalid.',
    );
  }

  final directory = await getTemporaryDirectory();
  final apkPath =
      '${directory.path}${Platform.pathSeparator}'
      'ssc_door_openclose_${update.latestVersion}.apk';

  final dio = Dio(
    BaseOptions(
      followRedirects: true,
      maxRedirects: 5,
      receiveTimeout: const Duration(minutes: 2),
      headers: const {
        'Accept':
            'application/vnd.android.package-archive,application/octet-stream,*/*',
        'User-Agent': 'SSC-DoorGuard-Android-Updater/1.0',
      },
      validateStatus: (status) =>
          status != null && status >= 200 && status < 300,
    ),
  );

  try {
    final response = await dio.download(update.apkUrl, apkPath);
    final statusCode = response.statusCode ?? 0;
    if (statusCode < 200 || statusCode >= 300) {
      throw AndroidApkUpdateException(
        'Download',
        'GitHub did not return an APK.',
        statusCode: statusCode,
      );
    }
  } on DioException catch (error) {
    final statusCode = error.response?.statusCode;
    throw AndroidApkUpdateException(
      'Download',
      error.message?.isNotEmpty == true
          ? error.message!
          : 'Unable to download the configured APK URL.',
      statusCode: statusCode,
    );
  } catch (error) {
    if (error is AndroidApkUpdateException) rethrow;
    throw AndroidApkUpdateException('Download', error.toString());
  }

  final file = File(apkPath);
  if (!await file.exists()) {
    throw const AndroidApkUpdateException(
      'Download verification',
      'The APK file was not saved.',
    );
  }

  final fileLength = await file.length();
  if (fileLength < 128) {
    throw AndroidApkUpdateException(
      'Download verification',
      'Downloaded file is too small ($fileLength bytes).',
    );
  }

  if (!await validateDownloadedApkFile(apkPath)) {
    throw const AndroidApkUpdateException(
      'Download verification',
      'Downloaded file is not a valid APK ZIP package.',
    );
  }

  final result = await OpenFilex.open(
    apkPath,
    type: 'application/vnd.android.package-archive',
  );
  if (result.type != ResultType.done) {
    throw AndroidApkUpdateException(
      'Installation',
      result.message.isNotEmpty
          ? result.message
          : 'Android could not open the package installer.',
    );
  }
}
