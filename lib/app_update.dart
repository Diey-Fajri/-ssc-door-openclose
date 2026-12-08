import 'dart:convert';
import 'package:http/http.dart' as http;

const githubOwner = 'Diey-Fajri';
const githubRepository = '-ssc-door-openclose';
const githubLatestReleaseUrl =
    'https://api.github.com/repos/Diey-Fajri/-ssc-door-openclose/releases/latest';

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

Future<AppUpdateInfo?> fetchAppUpdate() async {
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

  if (response.statusCode != 200) return null;

  final decoded = jsonDecode(response.body);
  if (decoded is! Map<String, dynamic>) return null;
  if (decoded['draft'] == true || decoded['prerelease'] == true) return null;

  final tagName = decoded['tag_name'] as String?;
  if (tagName == null) return null;
  final version = parseStableReleaseVersion(tagName);
  if (version == null) return null;

  final assets = decoded['assets'];
  if (assets is! List) return null;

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
  if (apkUrl == null) return null;

  return AppUpdateInfo(
    latestVersion: version,
    apkUrl: apkUrl,
    releaseNotes: decoded['body'] as String? ?? '',
  );
}

bool hasNewerVersion(String currentVersion, AppUpdateInfo update) {
  return compareSemanticVersions(update.latestVersion, currentVersion) > 0;
}
