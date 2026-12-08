import 'admin_config.dart';
import 'admin_screens.dart';
import 'app_theme.dart';
import 'door_model.dart';
import 'door_screens.dart';
import 'reusable_widgets.dart';
import 'user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:ui';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';

import 'app_update.dart';
import 'event_history_report.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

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
        onDoorStatusChanged: () => setState(() => _index = 0),
      ),
      ProfilePage(profile: widget.profile),
      if (isAdmin) const AdminPage(),
    ];

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      if (canMonitor)
        const NavigationDestination(
          icon: Icon(Icons.event_note_outlined),
          selectedIcon: Icon(Icons.event_note_rounded),
          label: 'Event',
        ),
      const NavigationDestination(
        icon: Icon(Icons.qr_code_scanner_rounded),
        selectedIcon: Icon(Icons.qr_code_scanner_rounded),
        label: 'Scan',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profile',
      ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings_rounded),
          label: 'Admin',
        ),
    ];

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: pages),
        ),
        bottomNavigationBar: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7E8BA7).withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: NavigationBar(
              height: 70,
              elevation: 0,
              backgroundColor: Colors.transparent,
              indicatorColor: AppColors.lavender.withValues(alpha: 0.75),
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              selectedIndex: _index,
              onDestinationSelected: (index) => setState(() => _index = index),
              destinations: destinations,
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('doors')
          .where('status', isEqualTo: 'opened')
          .where('active', isEqualTo: true)
          .snapshots(),
      builder: (context, snapshot) {
        final openedDoors = snapshot.hasData
            ? snapshot.data!.docs.map(DoorModel.fromSnapshot).toList()
            : <DoorModel>[];
        final openedGroups = DoorModel.groupOpenedByLocationType(openedDoors);
        final mallOpened = openedGroups['MALL'] ?? const <DoorModel>[];
        final hyperOpened = openedGroups['HYPER'] ?? const <DoorModel>[];
        final openedDoorCount = openedDoors.length;

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                height: 286,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF6688C2),
                      Color(0xFFB8CAE3),
                      Color(0xFFF2F5FA),
                    ],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _BuildingSkyPainter()),
                    Padding(
                      padding: EdgeInsets.only(
                        top: MediaQuery.paddingOf(context).top + 12,
                        left: 20,
                        right: 20,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.60),
                              ),
                            ),
                            child: const Icon(
                              Icons.shield_outlined,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SSC',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                                Text(
                                  'Door Opening / Closing',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.84),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircleAvatar(
                                  radius: 13,
                                  backgroundColor: Color(0xFFCBDDF5),
                                  child: Icon(
                                    Icons.person,
                                    size: 16,
                                    color: Color(0xFF2D62A0),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  profile.name.isEmpty ? 'User' : profile.name,
                                  style: const TextStyle(
                                    color: Color(0xFF2A3A52),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: Color(0xFF2A3A52),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    color: Colors.white.withValues(alpha: 0.92),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: Color(0xFF40A96F),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'System Online',
                          style: TextStyle(
                            color: Color(0xFF2A3A52),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _formatHomeDate(now),
                          style: const TextStyle(
                            color: Color(0xFF7A8290),
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.access_time_rounded,
                          size: 15,
                          color: Color(0xFF7A8290),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    color: const Color(0xFFFDFEFF),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.door_front_door_outlined,
                              color: Color(0xFF2F5596),
                              size: 28,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Doors Currently Opened',
                                style: TextStyle(
                                  color: Color(0xFF2A3A52),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Text(
                              '$openedDoorCount',
                              style: const TextStyle(
                                color: Color(0xFF2F5596),
                                fontWeight: FontWeight.w900,
                                fontSize: 30,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (openedDoorCount == 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Text(
                              'No opened doors',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        else ...[
                          _OpenedGroupHeader(
                            title: 'MALL',
                            count: mallOpened.length,
                          ),
                          if (mallOpened.isEmpty)
                            const Padding(
                              padding: EdgeInsets.fromLTRB(4, 4, 4, 10),
                              child: Text(
                                'No opened MALL doors',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else
                            ...mallOpened.map(
                              (door) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _OpenedDoorTile(door: door),
                              ),
                            ),
                          const SizedBox(height: 4),
                          _OpenedGroupHeader(
                            title: 'HYPER',
                            count: hyperOpened.length,
                          ),
                          if (hyperOpened.isEmpty)
                            const Padding(
                              padding: EdgeInsets.fromLTRB(4, 4, 4, 2),
                              child: Text(
                                'No opened HYPER doors',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else
                            ...hyperOpened.map(
                              (door) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _OpenedDoorTile(door: door),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _HomeShortcut(
                          title: 'Mall',
                          icon: Icons.shopping_bag_rounded,
                          color: const Color(0xFF2F5596),
                          background: const Color(0xFFF1F6FC),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DoorCollectionPage(
                                category: 'MALL',
                                profile: profile,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HomeShortcut(
                          title: 'Hyper',
                          icon: Icons.shopping_cart_rounded,
                          color: const Color(0xFF7B55A6),
                          background: const Color(0xFFF6F1FB),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DoorCollectionPage(
                                category: 'HYPER',
                                profile: profile,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HomeShortcut(
                          title: 'Doors',
                          icon: Icons.meeting_room_rounded,
                          color: const Color(0xFF2C6675),
                          background: const Color(0xFFEEF8F6),
                          onTap: () {
                            final uid =
                                FirebaseAuth.instance.currentUser?.uid ?? '';
                            if (AdminConfig.isAdminUid(uid))
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminPage(),
                                ),
                              );
                          },
                        ),
                      ),
                    ],
                  ),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatHomeDate(DateTime value) {
    final local = value.toUtc().add(const Duration(hours: 8));
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year}  $hour:$minute';
  }
}

class EventLogPage extends StatefulWidget {
  const EventLogPage({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EventLogPage> createState() => _EventLogPageState();
}

class _EventLogPageState extends State<EventLogPage> {
  DateTime? _selectedDate;
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    final Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection('door_history')
        .orderBy('timestamp', descending: true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Log'),
        actions: [
          IconButton(
            tooltip: _selectedDate == null
                ? 'Filter by date'
                : 'Date: ${_formatDate(_selectedDate!)}',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: _pickDate,
          ),
          IconButton(
            tooltip: 'Download Excel',
            icon: _isExporting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            onPressed: _isExporting ? null : () => _showExportOptions(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 18),
                    label: Text(
                      _selectedDate == null
                          ? 'All dates'
                          : _formatDate(_selectedDate!),
                    ),
                  ),
                ),
                if (_selectedDate != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Clear date filter',
                    onPressed: () => setState(() => _selectedDate = null),
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Unable to load event log',
                    message: snapshot.error.toString(),
                  );
                if (snapshot.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                var docs = snapshot.data!.docs;
                if (_selectedDate != null) {
                  docs = docs.where((doc) {
                    final timestamp = doc.data()['timestamp'];
                    if (timestamp is! Timestamp) return false;
                    final local = timestamp.toDate().toUtc().add(
                      const Duration(hours: 8),
                    );
                    return local.year == _selectedDate!.year &&
                        local.month == _selectedDate!.month &&
                        local.day == _selectedDate!.day;
                  }).toList();
                }
                if (docs.isEmpty)
                  return const EmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'No events',
                    message: 'No door events match this date.',
                  );

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final status = data['new_status'] as String? ?? '';
                    final timestamp = data['timestamp'];
                    final qrId = data['qr_id'] as String? ?? '';
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: status == 'opened'
                                    ? AppColors.opened
                                    : AppColors.closed,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (index != docs.length - 1)
                              Container(
                                width: 2,
                                height: 88,
                                color: AppColors.border,
                              ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child:
                                            FutureBuilder<
                                              DocumentSnapshot<
                                                Map<String, dynamic>
                                              >
                                            >(
                                              future: qrId.isEmpty
                                                  ? null
                                                  : FirebaseFirestore.instance
                                                        .collection('doors')
                                                        .doc(qrId)
                                                        .get(),
                                              builder: (context, doorSnapshot) {
                                                var title = 'Door';
                                                if (doorSnapshot
                                                            .connectionState ==
                                                        ConnectionState.done &&
                                                    doorSnapshot.hasData &&
                                                    doorSnapshot.data!.exists) {
                                                  title =
                                                      doorSnapshot.data!
                                                              .data()?['location']
                                                          as String? ??
                                                      'Door';
                                                }
                                                return Text(
                                                  title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                );
                                              },
                                            ),
                                      ),
                                      StatusBadge(
                                        status: status,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${data['previous_status']} â†’ ${data['new_status']}',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${data['user_name'] ?? ''} â€¢ ${data['user_badge'] ?? ''}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  if (timestamp is Timestamp) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      _format(timestamp.toDate()),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _format(DateTime value) {
    final local = value.toUtc().add(const Duration(hours: 8));
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}  $hour:$minute';
  }

  Future<void> _exportExcel(
    BuildContext context, {
    DateTime? startDate,
    DateTime? endDate,
    int? latestLimit,
  }) async {
    if (_isExporting) return;
    if (mounted) setState(() => _isExporting = true);

    try {
      final collection = FirebaseFirestore.instance.collection('door_history');
      final events = <HistoryEvent>[];
      DocumentSnapshot<Map<String, dynamic>>? lastDocument;

      while (true) {
        var query = collection.orderBy('timestamp', descending: true);
        if (startDate != null && endDate != null) {
          final startUtc = DateTime.utc(
            startDate.year,
            startDate.month,
            startDate.day,
          ).subtract(const Duration(hours: 8));
          final endUtc = DateTime.utc(
            endDate.year,
            endDate.month,
            endDate.day,
            23,
            59,
            59,
          ).subtract(const Duration(hours: 8));
          query = query.where(
            'timestamp',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startUtc),
          );
          query = query.where(
            'timestamp',
            isLessThanOrEqualTo: Timestamp.fromDate(endUtc),
          );
        }

        final remaining = latestLimit == null
            ? 500
            : latestLimit - events.length;
        if (remaining <= 0) break;
        query = query.limit(remaining < 500 ? remaining : 500);
        if (lastDocument != null)
          query = query.startAfterDocument(lastDocument);

        final page = await query.get();
        if (page.docs.isEmpty) break;
        lastDocument = page.docs.last;

        for (final doc in page.docs) {
          final data = doc.data();
          final timestamp = data['timestamp'];
          if (timestamp is! Timestamp) continue;

          final status = (data['new_status'] as String? ?? '')
              .toLowerCase()
              .trim();
          if (status != 'opened' && status != 'closed') continue;

          final qrId = data['qr_id'] as String? ?? '';
          var location = '';
          var doorId = data['door_id'] as String? ?? '';
          var zone = '';

          if (qrId.isNotEmpty) {
            final door = await FirebaseFirestore.instance
                .collection('doors')
                .doc(qrId)
                .get();
            if (door.exists) {
              final doorData = door.data() ?? const <String, dynamic>{};
              location = doorData['location'] as String? ?? '';
              doorId = doorData['door_id'] as String? ?? doorId;
              zone = doorData['zone'] as String? ?? '';
            }
          }

          events.add(
            HistoryEvent(
              status: status,
              timestamp: timestamp.toDate(),
              doorKey: qrId,
              doorId: doorId,
              location: location,
              zone: zone,
              userName: data['user_name'] as String? ?? '',
              badgeId: data['user_badge'] as String? ?? '',
            ),
          );
        }

        if (page.docs.length < 500) break;
        if (latestLimit != null && events.length >= latestLimit) break;
      }

      if (events.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No event records found for the selected download option.',
            ),
          ),
        );
        return;
      }

      final cycles = eventLogCycles(events);
      final bytes = Uint8List.fromList(buildEventHistoryXlsx(cycles));

      String fileName;
      if (startDate != null && endDate != null) {
        fileName =
            'SSC_EventLog_${_fileDate(startDate)}_to_${_fileDate(endDate)}.xlsx';
      } else if (latestLimit != null) {
        fileName = 'SSC_EventLog_Latest_$latestLimit.xlsx';
      } else {
        fileName = 'SSC_EventLog_All_Dates.xlsx';
      }

      if (Platform.isAndroid) {
        const channel = MethodChannel('ssc/downloads');
        await channel.invokeMethod<String>('saveDownload', {
          'fileName': fileName,
          'bytes': bytes,
        });
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Downloaded to Android Downloads: $fileName')),
        );
        return;
      }

      late Directory directory;
      if (Platform.isWindows) {
        final userProfile = Platform.environment['USERPROFILE'];
        directory = Directory(
          '${userProfile ?? r'C:\Users'}${Platform.pathSeparator}Downloads',
        );
      } else if (Platform.isMacOS || Platform.isLinux) {
        final home = Platform.environment['HOME'];
        directory = Directory(
          '${home ?? ''}${Platform.pathSeparator}Downloads',
        );
      } else {
        directory = await getTemporaryDirectory();
      }

      if (!await directory.exists()) await directory.create(recursive: true);
      final file = File('${directory.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Downloaded ${cycles.length} door cycles: ${file.path}',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to export Excel: $error')));
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _fileDate(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> _showExportOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Download Event Log',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.date_range_rounded),
                title: const Text('Date to Date'),
                subtitle: const Text('Select a start and end date'),
                onTap: () => Navigator.pop(sheetContext, 'range'),
              ),
              ListTile(
                leading: const Icon(Icons.history_toggle_off_rounded),
                title: const Text('All Dates'),
                subtitle: const Text('Export the complete event history'),
                onTap: () => Navigator.pop(sheetContext, 'all'),
              ),
              ListTile(
                leading: const Icon(Icons.new_releases_outlined),
                title: const Text('Latest Records'),
                subtitle: const Text('Export the 500 latest events'),
                onTap: () => Navigator.pop(sheetContext, 'latest'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == 'range') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(
          start:
              _selectedDate ?? DateTime.now().subtract(const Duration(days: 7)),
          end: _selectedDate ?? DateTime.now(),
        ),
      );
      if (range != null)
        await _exportExcel(context, startDate: range.start, endDate: range.end);
    } else if (choice == 'all') {
      await _exportExcel(context);
    } else if (choice == 'latest') {
      await _exportExcel(context, latestLimit: 500);
    }
  }

  String _formatDate(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _selectedDate = picked);
  }
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({
    super.key,
    required this.profile,
    this.onDoorStatusChanged,
  });

  final UserProfile profile;
  final VoidCallback? onDoorStatusChanged;

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _processing = false;

  @override
  void dispose() {
    if (_controller.value.torchState == TorchState.on) {
      _controller.toggleTorch();
    }
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleQr(String qrId) async {
    if (_processing) return;
    setState(() => _processing = true);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('doors')
          .doc(qrId)
          .get();
      if (!snapshot.exists) throw Exception('Door not found for QR ID: $qrId');

      final door = DoorModel.fromSnapshot(snapshot);
      if (!door.active) throw Exception('This door is inactive');
      if (door.qrId != qrId) throw Exception('QR ID mismatch');

      await _controller.stop();
      if (!mounted) return;

      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => DoorDetailsPage(
            door: door,
            profile: widget.profile,
            onStatusChanged: widget.onDoorStatusChanged,
          ),
        ),
      );

      if (mounted) await _controller.start();
    } on FirebaseException catch (error) {
      if (!mounted) return;
      final message = error.code == 'permission-denied'
          ? 'Permission denied. Your account must be active and the deployed Firestore rules must allow door reads.'
          : 'Unable to read scanned door: ${error.message ?? error.code}';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Scan QR',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            errorBuilder: (context, error) => Container(
              color: const Color(0xFF18202E),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(32),
              child: GlassCard(
                color: Colors.white.withValues(alpha: 0.12),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.no_photography_outlined,
                      size: 38,
                      color: Colors.white,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Camera unavailable',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Please allow camera permission and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull;
              final value = code?.rawValue;
              if (value != null && value.isNotEmpty) _handleQr(value);
            },
          ),
          Container(color: Colors.black.withValues(alpha: 0.20)),
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.90),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ice.withValues(alpha: 0.20),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Text(
                    'SCAN DOOR QR',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 18,
            right: 18,
            child: ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) {
                final isOn = state.torchState == TorchState.on;
                final unavailable = state.torchState == TorchState.unavailable;
                return GestureDetector(
                  onTap: unavailable
                      ? null
                      : () async {
                          try {
                            await _controller.toggleTorch();
                          } catch (_) {
                            if (!mounted) return;
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Flashlight could not be changed',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 64,
                    constraints: const BoxConstraints(minWidth: 112),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      gradient: isOn
                          ? const LinearGradient(
                              colors: [Color(0xFFE9F6D9), Color(0xFFDFF2EC)],
                            )
                          : LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.88),
                                AppColors.ice.withValues(alpha: 0.88),
                              ],
                            ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.95),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 16,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Opacity(
                      opacity: unavailable ? 0.45 : 1,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOn
                                ? Icons.flashlight_on_rounded
                                : Icons.flashlight_off_rounded,
                            color: isOn ? AppColors.opened : AppColors.navyDark,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isOn ? 'ON' : 'OFF',
                            style: TextStyle(
                              color: isOn
                                  ? AppColors.opened
                                  : AppColors.navyDark,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: GlassCard(
              color: Colors.white.withValues(alpha: 0.92),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Text(
                _processing
                    ? 'Updating door status...'
                    : 'Align the QR code inside the frame',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isAdmin = AdminConfig.isAdminUid(user?.uid ?? '');

    return GlassBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          const Text(
            'Profile',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 18),
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.lavender, AppColors.ice],
                    ),
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Center(
                    child: Text(
                      profile.name.isEmpty
                          ? 'U'
                          : profile.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.name.isEmpty ? 'User' : profile.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        user?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (isAdmin)
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: AppColors.lavender.withValues(alpha: 0.72),
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminPage()),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings_rounded,
                      color: AppColors.navyDark,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Admin Mode',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _ProfileMenu(
                  icon: Icons.person_outline_rounded,
                  label: 'My Account',
                  detail: profile.badge.isEmpty
                      ? 'No badge set'
                      : profile.badge,
                ),
                const Divider(
                  height: 1,
                  indent: 58,
                  endIndent: 18,
                  color: Color(0xFFF0F1F6),
                ),
                _ProfileMenu(
                  icon: Icons.settings_outlined,
                  label: 'App Settings',
                  detail: 'Preferences',
                ),
                const Divider(
                  height: 1,
                  indent: 58,
                  endIndent: 18,
                  color: Color(0xFFF0F1F6),
                ),
                const _AboutAppMenu(),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () async => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: Color(0xFFEAC6CE)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              backgroundColor: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({
    required this.icon,
    required this.label,
    required this.detail,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.ice.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: AppColors.navyDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
            ),
            Text(
              detail,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.muted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _OpenedDoorTile extends StatelessWidget {
  const _OpenedDoorTile({required this.door});
  final DoorModel door;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFFEAF2FC).withValues(alpha: 0.82),
                Colors.white.withValues(alpha: 0.46),
              ],
            ),
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.88)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7D93B5).withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5E2F2).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                child: const Icon(
                  Icons.apartment_rounded,
                  color: Color(0xFF3D638F),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      door.location.isEmpty ? 'Unnamed door' : door.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF2A3A52),
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Door ID: ${door.doorId.isEmpty ? '-' : door.doorId}',
                      style: const TextStyle(
                        color: Color(0xFF6E7A8D),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 3),
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future: door.lastHistoryId.isEmpty
                          ? null
                          : FirebaseFirestore.instance
                                .collection('door_history')
                                .doc(door.lastHistoryId)
                                .get(),
                      builder: (context, historySnapshot) {
                        final data = historySnapshot.data?.data();
                        final timestamp = data?['timestamp'];
                        final name = data?['user_name'] as String? ?? '';
                        if (timestamp is Timestamp)
                          return Text(
                            'Opened ${_formatMalaysiaTime(timestamp.toDate())}${name.isEmpty ? '' : ' â€¢ Opening By: $name'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.opened,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          );
                        return const Text(
                          'Opening details unavailable',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const StatusBadge(status: 'opened', compact: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenedGroupHeader extends StatelessWidget {
  const _OpenedGroupHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.text,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.lavender,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.navyDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildingSkyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final building = Paint()
      ..color = const Color(0xFF5D78A3).withValues(alpha: 0.58);
    final light = Paint()
      ..color = const Color(0xFFE7EEF7).withValues(alpha: 0.74);
    final baseY = size.height - 24;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.16, 138, size.width * 0.84, baseY - 138),
        const Radius.circular(4),
      ),
      building,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.44, 118, size.width * 0.43, baseY - 118),
        const Radius.circular(4),
      ),
      building,
    );

    for (var col = 0; col < 9; col++) {
      for (var row = 0; row < 6; row++) {
        final left = size.width * 0.18 + col * 34.0;
        final top = 154.0 + row * 20.0;
        if (left > size.width) break;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top, 20, 10),
            const Radius.circular(2),
          ),
          (row + col) % 3 == 0 ? light : building,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HomeShortcut extends StatelessWidget {
  const _HomeShortcut({
    required this.title,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });
  final String title;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(22));
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            height: 92,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  background.withValues(alpha: 0.82),
                  Colors.white.withValues(alpha: 0.42),
                ],
              ),
              borderRadius: radius,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.90),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF829BB8).withValues(alpha: 0.16),
                  blurRadius: 18,
                  spreadRadius: 1,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.52),
                  blurRadius: 8,
                  offset: const Offset(-3, -3),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 31),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatMalaysiaTime(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} $hour:$minute';
}

class _AboutAppMenu extends StatefulWidget {
  const _AboutAppMenu();

  @override
  State<_AboutAppMenu> createState() => _AboutAppMenuState();
}

class _AboutAppMenuState extends State<_AboutAppMenu> {
  String _detail = 'Checking versionâ€¦';
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _packageInfo = info;
      _detail = 'SSC DoorGuard • Version ${info.version} (${info.buildNumber})';
    });
  }

  Future<void> _checkForUpdate() async {
    if (_packageInfo == null) await _load();
    if (!mounted || _packageInfo == null) return;

    try {
      final update = await fetchAppUpdate();
      if (!mounted) return;
      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to check for app updates.')),
        );
        return;
      }

      if (!hasNewerVersion(_packageInfo!.version, update)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You are using the latest version.')),
        );
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => AlertDialog(
          title: const Text('SSC DoorGuard Update'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current: ${_packageInfo!.version} (${_packageInfo!.buildNumber})',
              ),
              Text('Latest: ${update.latestVersion}'),
              if (update.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(update.releaseNotes),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('LATER'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                if (Platform.isAndroid) {
                  try {
                    final directory = await getTemporaryDirectory();
                    final apkPath =
                        '${directory.path}${Platform.pathSeparator}ssc_door_openclose_${update.latestVersion}.apk';
                    await Dio().download(update.apkUrl, apkPath);
                    if (!context.mounted) return;
                    await OpenFilex.open(
                      apkPath,
                      type: 'application/vnd.android.package-archive',
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Unable to download or open the APK update.',
                        ),
                      ),
                    );
                  }
                } else {
                  final uri = Uri.parse(update.apkUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                }
              },
              child: const Text('UPDATE NOW'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to check for app updates.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileMenu(
      icon: Icons.info_outline_rounded,
      label: 'About App',
      detail: _detail,
      onTap: _checkForUpdate,
    );
  }
}
