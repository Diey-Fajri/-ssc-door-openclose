import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_update.dart';

class AppUpdateController {
  static const _checkInterval = Duration(hours: 24);

  static Future<void> checkAutomatically(BuildContext context) async {
    if (!context.mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final lastCheckKey = 'ssc_update_last_check_$uid';
    final lastNotifiedKey = 'ssc_update_last_notified_$uid';
    final lastCheck = prefs.getInt(lastCheckKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - lastCheck < _checkInterval.inMilliseconds) return;

    try {
      final update = await fetchAppUpdate();
      if (!context.mounted || update == null) return;
      await prefs.setInt(lastCheckKey, DateTime.now().millisecondsSinceEpoch);

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version.trim();
      if (!context.mounted || !hasNewerVersion(currentVersion, update)) return;

      final forced = requiresForcedVersionUpdate(currentVersion, update);
      final notifiedVersion = prefs.getString(lastNotifiedKey) ?? '';
      if (notifiedVersion == update.latestVersion && !forced) return;

      await prefs.setString(lastNotifiedKey, update.latestVersion);
      await showUpdateDialog(context, packageInfo, update);
    } on AppUpdateException {
    } catch (_) {}
  }

  static Future<void> checkManually(BuildContext context) async {
    if (!context.mounted) return;
    try {
      final update = await fetchAppUpdate();
      if (!context.mounted) return;
      if (update == null) {
        _showMessage(context, 'Unable to check for app updates.');
        return;
      }

      final packageInfo = await PackageInfo.fromPlatform();
      if (!context.mounted) return;
      final currentVersion = packageInfo.version.trim();
      if (!hasNewerVersion(currentVersion, update)) {
        _showMessage(context, 'You are using the latest version.');
        return;
      }

      await showUpdateDialog(context, packageInfo, update);
    } catch (error) {
      if (!context.mounted) return;
      final message = error is AppUpdateException
          ? error.message
          : 'Unable to check for app updates.';
      _showMessage(context, message);
    }
  }

  static Future<void> showUpdateDialog(
    BuildContext context,
    PackageInfo packageInfo,
    AppUpdateInfo update,
  ) async {
    if (!context.mounted) return;
    final forced = requiresForcedVersionUpdate(
      packageInfo.version.trim(),
      update,
    );

    await showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (dialogContext) => PopScope(
        canPop: !forced,
        child: AlertDialog(
          title: const Text('SSC DoorGuard Update'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Current: ${packageInfo.version}'),
              Text('Latest: ${update.latestVersion}'),
              if (update.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(update.releaseNotes),
              ],
            ],
          ),
          actions: [
            if (!forced)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('LATER'),
              ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await downloadAndOpenUpdate(context, update);
              },
              child: const Text('UPDATE NOW'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> downloadAndOpenUpdate(
    BuildContext context,
    AppUpdateInfo update,
  ) async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (update.apkUrl.isEmpty || !isValidUpdateDownloadUrl(update.apkUrl)) {
        if (context.mounted) {
          _showMessage(
            context,
            'No valid Android APK is available for this release.',
          );
        }
        return;
      }

      try {
        final directory = await getTemporaryDirectory();
        final apkPath =
            '${directory.path}${Platform.pathSeparator}'
            'ssc_door_openclose_${update.latestVersion}.apk';
        await Dio().download(update.apkUrl, apkPath);
        if (!context.mounted) return;

        if (!await validateDownloadedApkFile(apkPath)) {
          _showMessage(context, 'The downloaded APK is invalid.');
          return;
        }

        final result = await OpenFilex.open(
          apkPath,
          type: 'application/vnd.android.package-archive',
        );
        if (!context.mounted) return;
        if (result.type != ResultType.done) {
          _showMessage(
            context,
            'Unable to open the Android package installer.',
          );
        }
      } on DioException catch (error) {
        if (context.mounted) {
          _showMessage(
            context,
            'Unable to download the APK: ${error.message ?? error.type.name}',
          );
        }
      } catch (_) {
        if (context.mounted) {
          _showMessage(context, 'Unable to download or open the APK update.');
        }
      }
      return;
    }

    if (update.windowsUrl.isEmpty ||
        !isValidUpdateDownloadUrl(update.windowsUrl)) {
      if (context.mounted) {
        _showMessage(context, 'No valid Windows installer is available.');
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Install Windows Update'),
        content: const Text(
          'Close SSC DoorGuard before running the installer. Your application data and configuration will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _downloadWindowsInstaller(context, update);
            },
            child: const Text('DOWNLOAD'),
          ),
        ],
      ),
    );
  }

  static Future<void> _downloadWindowsInstaller(
    BuildContext context,
    AppUpdateInfo update,
  ) async {
    try {
      final directory = await getTemporaryDirectory();
      final installerPath =
          '${directory.path}${Platform.pathSeparator}'
          'ssc_door_openclose_${update.latestVersion}.exe';
      await Dio().download(update.windowsUrl, installerPath);
      if (!context.mounted) return;

      final result = await OpenFilex.open(installerPath);
      if (!context.mounted) return;
      if (result.type != ResultType.done) {
        _showMessage(context, 'Unable to open the Windows installer.');
      } else {
        _showMessage(
          context,
          'Close the app before completing Windows installation.',
        );
      }
    } on DioException catch (error) {
      if (context.mounted) {
        _showMessage(
          context,
          'Unable to download the Windows installer: ${error.message ?? error.type.name}',
        );
      }
    } catch (_) {
      if (context.mounted) {
        _showMessage(
          context,
          'Unable to download or open the Windows installer.',
        );
      }
    }
  }

  static void _showMessage(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
