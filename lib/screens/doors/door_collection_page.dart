import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/door_model.dart';
import '../../models/user_profile.dart';
import '../../theme/app_theme.dart';
import '../../widgets/reusable_widgets.dart';

class DoorCollectionPage extends StatelessWidget {
  const DoorCollectionPage({super.key, required this.category, required this.profile});

  final String category;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final locationType = category.toLowerCase();
    final query = FirebaseFirestore.instance
        .collection('doors')
        .where('status', isEqualTo: 'opened')
        .where('active', isEqualTo: true);

    return Scaffold(
      appBar: AppBar(title: Text(category == 'MALL' ? 'Mall Doors' : 'Hypermarket Doors')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(icon: Icons.cloud_off_outlined, title: 'Unable to load doors', message: snapshot.error.toString());
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final allOpened = snapshot.data!.docs.map(DoorModel.fromSnapshot).toList();
          final doors = DoorModel.openedForLocationType(allOpened, locationType);
          if (doors.isEmpty) {
            return EmptyState(icon: Icons.check_circle_outline_rounded, title: 'No opened doors', message: 'All $category doors are currently closed.');
          }

          doors.sort((a, b) => a.location.compareTo(b.location));
          return Column(children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                itemCount: doors.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DoorCard(door: doors[index], profile: profile),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.paddingOf(context).bottom),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
              child: Text('Total opened doors  •  ${doors.length}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]);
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
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      Container(width: 46, height: 46, decoration: BoxDecoration(color: AppColors.openedSoft, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.door_front_door_outlined, color: AppColors.opened)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(door.location, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Door ID: ${door.doorId.isEmpty ? '-' : door.doorId}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 4),
        FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: door.lastHistoryId.isEmpty ? null : FirebaseFirestore.instance.collection('door_history').doc(door.lastHistoryId).get(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final timestamp = data?['timestamp'];
            final name = data?['user_name'] as String? ?? '';
            if (timestamp is! Timestamp) return const Text('Opening details unavailable', style: TextStyle(color: AppColors.muted, fontSize: 12));
            final local = timestamp.toDate().toUtc().add(const Duration(hours: 8));
            final date = '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
            final time = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
            return Text('Opened $date $time${name.isEmpty ? '' : ' • Opening By: $name'}', style: const TextStyle(color: AppColors.opened, fontWeight: FontWeight.w700, fontSize: 12));
          },
        ),
      ])),
      const SizedBox(width: 8),
      const StatusBadge(status: 'opened', compact: true),
    ])));
  }
}
