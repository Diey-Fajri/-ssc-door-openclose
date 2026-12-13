import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/door_model.dart';
import '../../models/user_profile.dart';

class WindowsDashboardPage extends StatelessWidget {
  const WindowsDashboardPage({
    super.key,
    required this.profile,
    required this.onNavigate,
  });

  final UserProfile profile;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('doors').snapshots(),
      builder: (context, doorSnapshot) {
        final doors = doorSnapshot.hasData
            ? doorSnapshot.data!.docs.map(DoorModel.fromSnapshot).toList()
            : const <DoorModel>[];
        final total = doors.length;
        final opened = doors
            .where((door) => door.active && door.isOpened)
            .length;
        final closed = doors
            .where((door) => door.active && !door.isOpened)
            .length;
        final mall = doors.where((door) => door.active && door.isMall).length;
        final hyper = doors.where((door) => door.active && door.isHyper).length;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('door_history')
              .orderBy('timestamp', descending: true)
              .snapshots(),
          builder: (context, historySnapshot) {
            final history = historySnapshot.hasData
                ? historySnapshot.data!.docs
                : const <QueryDocumentSnapshot<Map<String, dynamic>>>[];

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DashboardHeader(profile: profile),
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 920;
                      final cards = <Widget>[
                        _SummaryCard(
                          title: 'Total Doors',
                          value: '$total',
                          icon: Icons.door_front_door_rounded,
                          iconColor: const Color(0xFF2867DC),
                          iconBackground: const Color(0xFFDDE8FB),
                        ),
                        _SummaryCard(
                          title: 'Closed',
                          value: '$closed',
                          icon: Icons.check_circle_rounded,
                          iconColor: const Color(0xFFD94A4A),
                          iconBackground: const Color(0xFFFFE1E1),
                          progress: total == 0 ? 0 : closed / total,
                          progressColor: const Color(0xFFF2B4B4),
                        ),
                        _SummaryCard(
                          title: 'Opened',
                          value: '$opened',
                          icon: Icons.meeting_room_rounded,
                          iconColor: const Color(0xFF2E9D67),
                          iconBackground: const Color(0xFFDFF3EA),
                          progress: total == 0 ? 0 : opened / total,
                          progressColor: const Color(0xFFBEE1D3),
                        ),
                        _SummaryCard(
                          title: 'Locations',
                          value: '2',
                          icon: Icons.location_city_rounded,
                          iconColor: const Color(0xFF6D7ED9),
                          iconBackground: const Color(0xFFE2E5FA),
                          footer: 'MALL $mall  •  HYPER $hyper',
                        ),
                      ];
                      if (compact) {
                        return GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.55,
                          children: cards,
                        );
                      }
                      return Row(
                        children: [
                          for (var i = 0; i < cards.length; i++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: i == cards.length - 1 ? 0 : 12,
                                ),
                                child: cards[i],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final liveMonitor = _LiveMonitorPreview(doors: doors);
                      final eventLog = _RecentEventPreview(
                        history: history,
                        doors: doors,
                      );
                      if (constraints.maxWidth < 1050) {
                        return Column(
                          children: [
                            SizedBox(height: 460, child: liveMonitor),
                            const SizedBox(height: 14),
                            SizedBox(height: 460, child: eventLog),
                          ],
                        );
                      }
                      return SizedBox(
                        height: 520,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 3, child: liveMonitor),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: eventLog),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _QuickActions(onNavigate: onNavigate),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFDDE8FB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.bar_chart_rounded,
            color: Color(0xFF2867DC),
            size: 28,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF253149),
                ),
              ),
              Text(
                'Real-time overview of all doors',
                style: TextStyle(fontSize: 13, color: Color(0xFF75819A)),
              ),
            ],
          ),
        ),
        _StatusPill(
          label: 'Online',
          color: const Color(0xFF36A27D),
          icon: Icons.circle,
        ),
        const SizedBox(width: 16),
        Container(height: 36, width: 1, color: const Color(0xFFDDE4EF)),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              profile.name.isEmpty ? 'PC Monitor' : profile.name,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: Color(0xFF253149),
              ),
            ),
          ],
        ),
        const SizedBox(width: 8),
        const CircleAvatar(
          radius: 22,
          backgroundColor: Color(0xFF26385A),
          child: Icon(Icons.person, color: Colors.white),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.icon,
  });
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    this.progress,
    this.progressColor,
    this.footer,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final double? progress;
  final Color? progressColor;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 126,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EBF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F2B50),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF253149),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 34,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF253149),
                  ),
                ),
                if (footer != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    footer!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF75819A),
                    ),
                  ),
                ],
                if (progress != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      backgroundColor: const Color(0xFFE9EEF5),
                      color: progressColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 32),
          ),
        ],
      ),
    );
  }
}

class _LiveMonitorPreview extends StatelessWidget {
  const _LiveMonitorPreview({required this.doors});
  final List<DoorModel> doors;

  List<DoorModel> _sortedForType(String type) {
    final shown =
        doors.where((door) {
          return type == 'mall' ? door.isMall : door.isHyper;
        }).toList()..sort((a, b) {
          final locationCompare = a.location.toLowerCase().compareTo(
            b.location.toLowerCase(),
          );
          if (locationCompare != 0) return locationCompare;
          return a.doorId.toLowerCase().compareTo(b.doorId.toLowerCase());
        });
    return shown;
  }

  Widget _buildLocationPanel(BuildContext context, String title, String type) {
    final shown = _sortedForType(type);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5EBF4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$title (${shown.length})',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('No doors available'))
                  : ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 8),
                      itemBuilder: (context, index) {
                        final door = shown[index];
                        final opened = door.status.toLowerCase() == 'opened';
                        return Row(
                          children: [
                            Container(
                              width: 8,
                              height: 38,
                              decoration: BoxDecoration(
                                color: opened
                                    ? const Color(0xFF2E9D67)
                                    : const Color(0xFFD94A4A),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    door.location.isEmpty
                                        ? 'Unknown location'
                                        : door.location,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF75819A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Door ID: ${door.doorId.isEmpty ? '-' : door.doorId}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    'QR ID: ${door.qrId.isEmpty ? '-' : door.qrId}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF75819A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: opened
                                    ? const Color(0xFFDFF3EA)
                                    : const Color(0xFFFFE1E1),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                opened ? 'OPENED' : 'CLOSED',
                                style: TextStyle(
                                  color: opened
                                      ? const Color(0xFF258865)
                                      : const Color(0xFFC94A4A),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EBF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Door Status',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLocationPanel(context, 'MALL', 'mall'),
                const SizedBox(width: 10),
                _buildLocationPanel(context, 'HYPER', 'hyper'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentEventPreview extends StatelessWidget {
  const _RecentEventPreview({required this.history, required this.doors});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> history;
  final List<DoorModel> doors;

  DoorModel? _findDoor(Map<String, dynamic> data) {
    final qrId = (data['qr_id'] as String? ?? '').trim().toUpperCase();
    final doorId = (data['door_id'] as String? ?? '').trim().toUpperCase();

    for (final door in doors) {
      if (qrId.isNotEmpty && door.qrId.trim().toUpperCase() == qrId) {
        return door;
      }
    }
    for (final door in doors) {
      if (doorId.isNotEmpty && door.doorId.trim().toUpperCase() == doorId) {
        return door;
      }
    }
    return null;
  }

  bool _belongsToLocation(Map<String, dynamic> data, String type) {
    final door = _findDoor(data);
    if (door != null) {
      return type == 'mall' ? door.isMall : door.isHyper;
    }
    final location = (data['location'] as String? ?? '').toUpperCase();
    final isHyper = location.contains('HYPER');
    return type == 'hyper' ? isHyper : !isHyper;
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp is! Timestamp) return 'Date unavailable';
    final local = timestamp.toDate().toUtc().add(const Duration(hours: 8));
    final date =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  Widget _buildEventPanel(BuildContext context, String title, String type) {
    final shown = history.where((doc) {
      return _belongsToLocation(doc.data(), type);
    }).toList();

    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5EBF4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$title (${shown.length})',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('No recent events'))
                  : ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 10),
                      itemBuilder: (context, index) {
                        final data = shown[index].data();
                        final status = (data['new_status'] as String? ?? '')
                            .trim()
                            .toLowerCase();
                        final opened = status == 'opened';
                        final closed = status == 'closed';
                        final door = _findDoor(data);
                        final resolvedLocation =
                            door?.location.isNotEmpty == true
                            ? door!.location
                            : ((data['location'] as String?)
                                          ?.trim()
                                          .isNotEmpty ==
                                      true
                                  ? (data['location'] as String).trim()
                                  : 'Unknown location');
                        final resolvedDoorId = door?.doorId.isNotEmpty == true
                            ? door!.doorId
                            : ((data['door_id'] as String?)
                                          ?.trim()
                                          .isNotEmpty ==
                                      true
                                  ? (data['door_id'] as String).trim()
                                  : '-');
                        final resolvedQrId = door?.qrId.isNotEmpty == true
                            ? door!.qrId
                            : ((data['qr_id'] as String?)?.trim().isNotEmpty ==
                                      true
                                  ? (data['qr_id'] as String).trim()
                                  : '-');
                        final name =
                            (data['user_name'] as String?)?.trim() ?? '';
                        final badge =
                            (data['user_badge'] as String?)?.trim() ?? '';

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 8,
                              height: 54,
                              decoration: BoxDecoration(
                                color: opened
                                    ? const Color(0xFF2E9D67)
                                    : closed
                                    ? const Color(0xFFD94A4A)
                                    : const Color(0xFF75819A),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    opened
                                        ? 'OPENED'
                                        : closed
                                        ? 'CLOSED'
                                        : 'UNKNOWN',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12,
                                      color: opened
                                          ? const Color(0xFF258865)
                                          : closed
                                          ? const Color(0xFFC94A4A)
                                          : const Color(0xFF75819A),
                                    ),
                                  ),
                                  Text(
                                    resolvedLocation,
                                    softWrap: true,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Door ID: $resolvedDoorId • QR ID: $resolvedQrId',
                                    softWrap: true,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF75819A),
                                    ),
                                  ),
                                  Text(
                                    _formatTimestamp(data['timestamp']),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF75819A),
                                    ),
                                  ),
                                  Text(
                                    '${opened
                                        ? 'Opened'
                                        : closed
                                        ? 'Closed'
                                        : 'Updated'} by: ${name.isEmpty ? 'Unknown user' : name} • Badge: ${badge.isEmpty ? '-' : badge}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF4D5D75),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EBF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Event Log',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildEventPanel(context, 'MALL', 'mall'),
                const SizedBox(width: 10),
                _buildEventPanel(context, 'HYPER', 'hyper'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EBF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Quick Actions",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final actions = <Widget>[
                _QuickAction(
                  icon: Icons.qr_code_2,
                  label: 'QR Generator',
                  onTap: () => onNavigate('QR Generator'),
                ),
                _QuickAction(
                  icon: Icons.download_rounded,
                  label: 'Export Excel',
                  onTap: () => onNavigate('Export Excel'),
                ),
              ];
              if (constraints.maxWidth < 560) {
                return GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.4,
                  children: actions,
                );
              }
              return Row(
                children: [
                  for (var i = 0; i < actions.length; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: i == actions.length - 1 ? 0 : 8,
                        ),
                        child: actions[i],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9FC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF2867DC)),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
