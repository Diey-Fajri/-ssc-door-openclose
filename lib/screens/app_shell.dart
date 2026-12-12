import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../admin_config.dart';
import '../app_update.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import 'admin/admin_page.dart';
import 'event_log_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'qr_scanner_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.profile});
  final UserProfile profile;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  final MobileScannerController _scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeCheckForUpdateOnStart(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scannerController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scannerController.start();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _scannerController.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isAdmin = AdminConfig.isAdminUid(uid);
    final role = widget.profile.role.trim().toLowerCase();
    final canMonitor = isAdmin || role == 'leader' || role == 'admin';

    final pages = <Widget>[
      HomePage(profile: widget.profile),
      if (canMonitor) EventLogPage(profile: widget.profile),
      QrScannerPage(
        profile: widget.profile,
        controller: _scannerController,
        onDoorStatusChanged: () => setState(() => _index = 0),
      ),
      ProfilePage(profile: widget.profile),
      if (isAdmin) const AdminPage(),
    ];

    final navItems = <_ModernNavItem>[
      const _ModernNavItem(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: 'Home',
        color: Color(0xFF6688C2),
      ),
      if (canMonitor)
        const _ModernNavItem(
          icon: Icons.event_note_outlined,
          selectedIcon: Icons.event_note_rounded,
          label: 'Event',
          color: Color(0xFF7B55A6),
        ),
      const _ModernNavItem(
        icon: Icons.qr_code_scanner_rounded,
        selectedIcon: Icons.qr_code_scanner_rounded,
        label: 'Scan',
        color: Color(0xFF2F5596),
      ),
      const _ModernNavItem(
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: 'Profile',
        color: Color(0xFF48A3A3),
      ),
      if (isAdmin)
        const _ModernNavItem(
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings_rounded,
          label: 'Admin',
          color: Color(0xFF8A68B8),
        ),
    ];

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: pages),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: _ModernBottomNavigationBar(
            selectedIndex: _index,
            items: navItems,
            onTap: (index) => setState(() => _index = index),
          ),
        ),
      ),
    );
  }

  Future<void> _maybeCheckForUpdateOnStart() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final lastCheckKey = 'ssc_update_last_check_$uid';
    final lastNotifiedKey = 'ssc_update_last_notified_$uid';
    final lastCheck = prefs.getInt(lastCheckKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - lastCheck < const Duration(hours: 24).inMilliseconds) return;
    await prefs.setInt(lastCheckKey, now);
    try {
      final update = await fetchAppUpdate();
      if (!mounted || update == null) return;
      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 0;
      if (!mounted || !hasNewerBuild(currentBuild, update)) return;
      final notifiedBuild = prefs.getInt(lastNotifiedKey) ?? 0;
      if (notifiedBuild == update.latestBuildNumber &&
          !requiresForcedUpdate(currentBuild, update))
        return;
      await prefs.setInt(lastNotifiedKey, update.latestBuildNumber);
      final forced = requiresForcedUpdate(currentBuild, update);
      await showDialog<void>(
        context: context,
        barrierDismissible: !forced,
        builder: (dialogContext) => AlertDialog(
          title: const Text('SSC DoorGuard Update'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current: ${packageInfo.version} (${packageInfo.buildNumber})',
              ),
              Text(
                'Latest: ${update.latestVersion} (${update.latestBuildNumber})',
              ),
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
              onPressed: () {
                Navigator.pop(dialogContext);
                _downloadAndOpenUpdate(update, context);
              },
              child: const Text('UPDATE NOW'),
            ),
          ],
        ),
      );
    } on AppUpdateException {
    } catch (_) {}
  }

  Future<void> _downloadAndOpenUpdate(
    AppUpdateInfo update,
    BuildContext callerContext,
  ) async {
    if (!Platform.isAndroid) {
      if (update.windowsUrl.isEmpty ||
          !isValidUpdateDownloadUrl(update.windowsUrl)) {
        ScaffoldMessenger.of(callerContext).showSnackBar(
          const SnackBar(
            content: Text(
              'No valid Windows installer is available for this release.',
            ),
          ),
        );
        return;
      }

      await showDialog<void>(
        context: callerContext,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Install Windows Update'),
          content: const Text(
            'The installer will be downloaded and opened. Close SSC DoorGuard before running the installer to avoid overwriting files while the app is running.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _downloadWindowsInstaller(update, callerContext);
              },
              child: const Text('DOWNLOAD'),
            ),
          ],
        ),
      );
      return;
    }

    if (update.apkUrl.isEmpty || !isValidUpdateDownloadUrl(update.apkUrl)) {
      ScaffoldMessenger.of(callerContext).showSnackBar(
        const SnackBar(
          content: Text('No valid Android APK is available for this release.'),
        ),
      );
      return;
    }

    try {
      final directory = await getTemporaryDirectory();
      final apkPath =
          '${directory.path}${Platform.pathSeparator}ssc_door_openclose_${update.latestVersion}.apk';
      await Dio().download(update.apkUrl, apkPath);
      if (!mounted) return;
      final result = await OpenFilex.open(
        apkPath,
        type: 'application/vnd.android.package-archive',
      );
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(callerContext).showSnackBar(
          const SnackBar(
            content: Text('Unable to open the Android package installer.'),
          ),
        );
      }
    } on DioException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(callerContext).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to download the APK: ${error.message ?? error.type.name}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(callerContext).showSnackBar(
        const SnackBar(
          content: Text('Unable to download or open the APK update.'),
        ),
      );
    }
  }

  Future<void> _downloadWindowsInstaller(
    AppUpdateInfo update,
    BuildContext callerContext,
  ) async {
    try {
      final directory = await getTemporaryDirectory();
      final installerPath =
          '${directory.path}${Platform.pathSeparator}ssc_door_openclose_${update.latestVersion}.exe';
      await Dio().download(update.windowsUrl, installerPath);
      if (!mounted) return;
      final result = await OpenFilex.open(installerPath);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(callerContext).showSnackBar(
          const SnackBar(
            content: Text('Unable to open the Windows installer.'),
          ),
        );
      }
    } on DioException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(callerContext).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to download the Windows installer: ${error.message ?? error.type.name}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(callerContext).showSnackBar(
        const SnackBar(
          content: Text('Unable to download or open the Windows installer.'),
        ),
      );
    }
  }
}

class _ModernNavItem {
  const _ModernNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Color color;
}

class _ModernBottomNavigationBar extends StatelessWidget {
  const _ModernBottomNavigationBar({
    required this.selectedIndex,
    required this.items,
    required this.onTap,
  });
  final int selectedIndex;
  final List<_ModernNavItem> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      height: 76,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.90)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF64759A).withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onTap(i),
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: i == selectedIndex
                              ? items[i].color.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          i == selectedIndex
                              ? items[i].selectedIcon
                              : items[i].icon,
                          color: i == selectedIndex
                              ? items[i].color
                              : AppColors.muted,
                          size: i == selectedIndex ? 25 : 23,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].label,
                        style: TextStyle(
                          fontSize: 10,
                          color: i == selectedIndex
                              ? items[i].color
                              : AppColors.muted,
                          fontWeight: i == selectedIndex
                              ? FontWeight.w900
                              : FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
