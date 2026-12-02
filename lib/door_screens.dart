import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'door_model.dart';
import 'reusable_widgets.dart';
import 'user_profile.dart';

class DoorCollectionPage extends StatelessWidget {
  const DoorCollectionPage({super.key, required this.category, required this.profile});

  final String category;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final locationType = category.toLowerCase();
    final query = FirebaseFirestore.instance
        .collection('doors')
        .where('location_type', isEqualTo: locationType)
        .where('status', isEqualTo: 'opened')
        .where('active', isEqualTo: true);

    return Scaffold(
      appBar: AppBar(
        title: Text(category == 'MALL' ? 'Mall Doors' : 'Hypermarket Doors'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(icon: Icons.cloud_off_outlined, title: 'Unable to load doors', message: snapshot.error.toString());
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final doors = snapshot.data!.docs
              .map(DoorModel.fromSnapshot)
              .where((door) =>
                  door.locationType == locationType &&
                  door.level.isNotEmpty &&
                  door.doorGroup.isNotEmpty)
              .toList();

          if (doors.isEmpty) {
            return EmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: 'No opened doors',
              message: 'All $category doors are currently closed.',
            );
          }

          final grouped = <String, Map<String, List<DoorModel>>>{};
          for (final door in doors) {
            grouped
                .putIfAbsent(door.level, () => {})
                .putIfAbsent(door.doorGroup, () => [])
                .add(door);
          }

          final levelOrder = category == 'HYPER'
              ? const ['BASEMENT 2', 'BASEMENT 1', 'SPACE LV3']
              : null;
          final levels = levelOrder == null
              ? grouped.keys.toList()
              : [
                  for (final level in levelOrder)
                    if (grouped.containsKey(level)) level,
                  for (final level in grouped.keys)
                    if (!levelOrder.contains(level)) level,
                ];

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  children: [
                    for (final level in levels) ...[
                      SectionHeader(title: level),
                      const SizedBox(height: 10),
                      for (final entry in grouped[level]!.entries) ...[
                        Text(
                          entry.key,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...entry.value.map((door) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _DoorCard(door: door, profile: profile),
                            )),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.paddingOf(context).bottom),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
                child: Text(
                  'Total opened doors  •  ${doors.length}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DoorCard extends StatelessWidget {
  const _DoorCard({required this.door, required this.profile});

  final DoorModel door;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => DoorDetailsPage(door: door, profile: profile)));
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.openedSoft, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.door_front_door_outlined, color: AppColors.opened),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(door.location, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              const StatusBadge(status: 'opened', compact: true),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class DoorDetailsPage extends StatefulWidget {
  const DoorDetailsPage({
    super.key,
    required this.door,
    required this.profile,
    this.onStatusChanged,
  });

  final DoorModel door;
  final UserProfile profile;
  final VoidCallback? onStatusChanged;

  @override
  State<DoorDetailsPage> createState() => _DoorDetailsPageState();
}

class _DoorDetailsPageState extends State<DoorDetailsPage> {
  bool _updating = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Door Details')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('doors').doc(widget.door.documentId).snapshots(),
        builder: (context, snapshot) {
          final current = snapshot.hasData && snapshot.data!.exists
              ? DoorModel.fromSnapshot(snapshot.data!)
              : widget.door;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              current.location,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                  ),
                            ),
                          ),
                          StatusBadge(status: current.status),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _DetailRow(label: 'Door ID', value: current.doorId),
                      _DetailRow(label: 'Location', value: current.location),
                      _DetailRow(label: 'Zone', value: current.zone),
                      _DetailRow(label: 'QR ID', value: current.qrId),
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: snapshot.hasData
                            ? (() {
                                final id = snapshot.data!.data()?['last_history_id'] as String?;
                                if (id == null || id.isEmpty) {
                                  return null;
                                }
                                return FirebaseFirestore.instance
                                    .collection('door_history')
                                    .doc(id)
                                    .snapshots();
                              })()
                            : null,
                        builder: (context, historySnapshot) {
                          final data = snapshot.data?.data();
                          final lastHistoryId = data?['last_history_id'] as String?;

                          if (snapshot.hasData &&
                              (lastHistoryId == null || lastHistoryId.isEmpty)) {
                            return const _DetailRow(
                              label: 'Opened By',
                              value: 'Legacy door — no history record',
                            );
                          }
                          if (historySnapshot.hasError) {
                            return const _DetailRow(
                              label: 'Opened By',
                              value: 'Not available',
                            );
                          }
                          if (!historySnapshot.hasData ||
                              !historySnapshot.data!.exists) {
                            return const _DetailRow(
                              label: 'Opened By',
                              value: 'Loading...',
                            );
                          }

                          final history = historySnapshot.data!.data()!;
                          final timestamp = history['timestamp'];
                          final newStatus = history['new_status'] as String?;
                          final actionLabel = newStatus == 'closed'
                              ? 'Closed By'
                              : 'Opened By';
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _DetailRow(
                                label: actionLabel,
                                value:
                                    '${history['user_name'] ?? 'Unknown'} • ${history['user_badge'] ?? ''}',
                              ),
                              _DetailRow(
                                label: 'Date @ Time',
                                value: timestamp is Timestamp
                                    ? _formatTimestamp(timestamp)
                                    : '—',
                              ),
                            ],
                          );
                        },
                      ),
                      _DetailRow(
                        label: 'Status',
                        value: current.status.toUpperCase(),
                      ),
                      const SizedBox(height: 18),
                      if (current.status == 'closed')
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _updating ? null : () => _changeStatus(current, 'opened'),
                            icon: _updating
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.lock_open_rounded),
                            label: const Text('OPEN DOOR'),
                          ),
                        )
                      else if (current.status == 'opened')
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _updating ? null : () => _changeStatus(current, 'closed'),
                            icon: _updating
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.lock_rounded),
                            label: const Text('CLOSE DOOR'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatTimestamp(Timestamp timestamp) {
    final date = timestamp.toDate();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}  $hour:$minute';
  }

  Future<void> _changeStatus(DoorModel current, String newStatus) async {
    if (_updating) return;
    setState(() => _updating = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Authentication required');

      final firestore = FirebaseFirestore.instance;
      final doorRef = firestore.collection('doors').doc(current.documentId);
      final historyRef = firestore.collection('door_history').doc();

      await firestore.runTransaction((transaction) async {
        final doorSnapshot = await transaction.get(doorRef);
        if (!doorSnapshot.exists) throw Exception('Door no longer exists');

        final latest = DoorModel.fromSnapshot(doorSnapshot);
        final previousStatus = latest.status;
        if (latest.status == newStatus) throw Exception('Door status has already changed');
        if (latest.status != 'closed' && latest.status != 'opened') throw Exception('Invalid current door status');
        if (!latest.active) throw Exception('Door is inactive');

        transaction.update(doorRef, {'status': newStatus, 'last_history_id': historyRef.id});
        transaction.set(historyRef, {
          'door_id': latest.doorId,
          'qr_id': latest.qrId,
          'user_uid': user.uid,
          'user_name': widget.profile.name,
          'user_badge': widget.profile.badge,
          'previous_status': previousStatus,
          'new_status': newStatus,
          'timestamp': FieldValue.serverTimestamp(),
        });
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(newStatus == 'opened' ? 'Door opened successfully' : 'Door closed successfully')));
      widget.onStatusChanged?.call();
      if (widget.onStatusChanged != null && mounted) {
        Navigator.of(context).pop();
      }
    } on FirebaseException catch (error) {
      if (!mounted) return;
      final message = error.code == 'permission-denied'
          ? 'Permission denied. Verify your account is active and this door is allowed by Firestore rules.'
          : 'Unable to update door: ${error.message ?? error.code}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 112, child: Text(label, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800))),
        ],
      ),
    );
  }
}
