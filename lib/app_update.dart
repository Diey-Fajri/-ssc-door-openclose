import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

const githubOwner = 'Diey-Fajri';
const githubRepository = '-ssc-door-openclose';
const githubLatestReleaseUrl =
    'https://api.github.com/repos/Diey-Fajri/-ssc-door-openclose/releases/latest';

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
  });

  final String latestVersion;
  final String apkUrl;
  final String releaseNotes;
}

String? parseStableReleaseVersion(String tagName) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$')
      .firstMatch(tagName.trim());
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

Future<AppUpdateInfo?> fetchAppUpdate() async {
  try {
    final response = await http
        .get(
          Uri.parse(githubLatestReleaseUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
            'User-Agent': 'SSC-DoorGuard-App',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 403 || response.statusCode == 429) {
      throw const AppUpdateException(
        'GitHub update service is temporarily busy. Please try again later.',
      );
    }
    if (response.statusCode == 404) {
      throw const AppUpdateException(
        'No stable GitHub release is available yet.',
      );
    }
    if (response.statusCode != 200) {
      throw AppUpdateException(
        'Unable to check updates (GitHub HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const AppUpdateException('GitHub returned an invalid release response.');
    }
    if (decoded['draft'] == true || decoded['prerelease'] == true) {
      return null;
    }

    final tagName = decoded['tag_name'] as String?;
    if (tagName == null) {
      throw const AppUpdateException('The latest release has no version tag.');
    }
    final version = parseStableReleaseVersion(tagName);
    if (version == null) {
      throw const AppUpdateException(
        'The latest release tag is not in vMAJOR.MINOR.PATCH format.',
      );
    }

    final assets = decoded['assets'];
    if (assets is! List) {
      throw const AppUpdateException('The latest release has no APK attachment.');
    }

    String? apkUrl;
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = asset['name'] as String?;
      final browserUrl = asset['browser_download_url'] as String?;
      if (name != null &&
          name.toLowerCase().endsWith('.apk') &&
          browserUrl != null) {
        apkUrl = browserUrl;
        break;
      }
    }
    if (apkUrl == null) {
      throw const AppUpdateException('The latest release has no APK attachment.');
    }

    return AppUpdateInfo(
      latestVersion: version,
      apkUrl: apkUrl,
      releaseNotes: decoded['body'] as String? ?? '',
    );
  } on AppUpdateException {
    rethrow;
  } on TimeoutException {
    throw const AppUpdateException(
      'The update check timed out. Check your internet connection.',
    );
  } on http.ClientException {
    throw const AppUpdateException(
      'No internet connection. Please try again.',
    );
  } catch (_) {
    throw const AppUpdateException(
      'Unable to contact GitHub for app updates.',
    );
  }
}

bool hasNewerVersion(String currentVersion, AppUpdateInfo update) {
  return compareSemanticVersions(update.latestVersion, currentVersion) > 0;
}
