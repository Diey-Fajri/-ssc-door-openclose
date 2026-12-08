import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'door_model.dart';
import 'qr_generator_screens.dart';
import 'reusable_widgets.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  String _filter = 'all';
  String _levelFilter = 'All levels';
  String _statusFilter = 'All status';
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Admin Management', style: TextStyle(fontWeight: FontWeight.w900))),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('doors').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const EmptyState(icon: Icons.cloud_off_outlined, title: 'Unable to load doors', message: 'Check your connection and try again.');
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

            final doors = snapshot.data!.docs.map(DoorModel.fromSnapshot).toList();
            final levels = <String>{'All levels', for (final door in doors) if (door.level.isNotEmpty) door.level}.toList();
            var shown = doors.where((door) {
              final matchesType = _filter == 'all' || door.effectiveLocationType == _filter;
              final matchesSearch = _search.text.isEmpty || '${door.location} ${door.doorId} ${door.qrId}'.toLowerCase().contains(_search.text.toLowerCase());
              final matchesLevel = _levelFilter == 'All levels' || door.level == _levelFilter;
              final matchesStatus = _statusFilter == 'All status' || (_statusFilter == 'Active' ? door.active : !door.active);
              return matchesType && matchesSearch && matchesLevel && matchesStatus;
            }).toList();

            return CustomScrollView(slivers: [
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.65, children: [
                  _SummaryCard(label: 'Total Doors', value: '${doors.length}', icon: Icons.door_front_door_rounded, color: AppColors.lavender),
                  _SummaryCard(label: 'Mall', value: '${doors.where((d) => d.isMall).length}', icon: Icons.storefront_rounded, color: AppColors.ice),
                  _SummaryCard(label: 'Hyper', value: '${doors.where((d) => d.isHyper).length}', icon: Icons.local_mall_rounded, color: AppColors.pink),
                  _SummaryCard(label: 'Inactive', value: '${doors.where((d) => !d.active).length}', icon: Icons.pause_circle_outline_rounded, color: AppColors.closedSoft),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _ActionCard(title: 'Add Door', icon: Icons.add_circle_outline_rounded, color: AppColors.mint, onTap: () => _openEditor(context))),
                  const SizedBox(width: 10),
                  Expanded(child: _ActionCard(title: 'QR Generator', icon: Icons.qr_code_2_outlined, color: AppColors.ice, onTap: () => _openQrGenerator(context))),
                ]),
                const SizedBox(height: 18),
                const Text('Door Management', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.text)),
                const SizedBox(height: 12),
                TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Search door', prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted))),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: ['all', 'mall', 'hyper'].map((value) {
                  final selected = _filter == value;
                  final label = value == 'all' ? 'All' : value == 'mall' ? 'Mall' : 'Hyper';
                  return ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => setState(() => _filter = value), selectedColor: AppColors.lavender, backgroundColor: Colors.white.withValues(alpha: 0.72), side: BorderSide.none, labelStyle: TextStyle(fontWeight: FontWeight.w800, color: selected ? AppColors.navyDark : AppColors.muted));
                }).toList()),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: DropdownButtonFormField<String>(initialValue: levels.contains(_levelFilter) ? _levelFilter : 'All levels', items: levels.map((v) => DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => _levelFilter = v ?? 'All levels'))),
                  const SizedBox(width: 10),
                  Expanded(child: DropdownButtonFormField<String>(initialValue: _statusFilter, items: const ['All status', 'Active', 'Inactive'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _statusFilter = v ?? 'All status'))),
                ]),
              ]))),
              if (shown.isEmpty) const SliverFillRemaining(child: EmptyState(icon: Icons.door_front_door_outlined, title: 'No doors found', message: 'Try changing filters or add a door.')),
              SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), sliver: SliverList.separated(itemCount: shown.length, separatorBuilder: (_, _) => const SizedBox(height: 10), itemBuilder: (_, index) {
                final door = shown[index];
                return _AdminDoorCard(door: door, onEdit: () => _openEditor(context, door: door));
              })),
            ]);
          },
        ),
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, {DoorModel? door}) async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: Colors.transparent, builder: (_) => DoorEditorSheet(door: door));
  }

  Future<void> _openQrGenerator(BuildContext context) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const QrGeneratorPage()));
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value, required this.icon, required this.color});
  final String label, value; final IconData icon; final Color color;
  @override
  Widget build(BuildContext context) => GlassCard(padding: const EdgeInsets.all(14), color: color.withValues(alpha: 0.68), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Row(children: [Icon(icon, color: AppColors.navyDark, size: 20), const Spacer(), Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.text))]), const SizedBox(height: 8), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted, fontSize: 12))]));
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.title, required this.icon, required this.color, this.onTap});
  final String title; final IconData icon; final Color color; final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: GlassCard(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16), color: color.withValues(alpha: 0.64), child: Row(children: [Icon(icon, color: AppColors.navyDark), const SizedBox(width: 8), Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.text)))])));
}

class _AdminDoorCard extends StatelessWidget {
  const _AdminDoorCard({required this.door, required this.onEdit});
  final DoorModel door; final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => GlassCard(padding: const EdgeInsets.all(14), child: Row(children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: door.active ? AppColors.openedSoft : AppColors.closedSoft, borderRadius: BorderRadius.circular(15)), child: Icon(Icons.door_front_door_outlined, color: door.active ? AppColors.opened : AppColors.danger)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(door.location.isEmpty ? 'Unnamed door' : door.location, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.text)), const SizedBox(height: 5), Text('${door.effectiveLocationType.toUpperCase()}  •  ${door.level.isEmpty ? 'No level' : door.level}', style: const TextStyle(color: AppColors.muted, fontSize: 12)), const SizedBox(height: 7), StatusBadge(status: door.active ? 'Active' : 'Inactive', compact: true)])), IconButton(onPressed: onEdit, tooltip: 'Edit door', icon: const Icon(Icons.edit_outlined, color: AppColors.navyDark))]));
}

class DoorEditorSheet extends StatefulWidget {
  const DoorEditorSheet({super.key, this.door});

  final DoorModel? door;

  @override
  State<DoorEditorSheet> createState() => _DoorEditorSheetState();
}

class _DoorEditorSheetState extends State<DoorEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _doorId;
  late final TextEditingController _qrId;
  late final TextEditingController _location;
  late final TextEditingController _zone;
  late final TextEditingController _level;
  late final TextEditingController _doorGroup;
  late String _locationType;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final door = widget.door;
    _doorId = TextEditingController(text: door?.doorId ?? '');
    _qrId = TextEditingController(text: door?.qrId ?? '');
    _location = TextEditingController(text: door?.location ?? '');
    _zone = TextEditingController(text: door?.zone ?? '');
    _level = TextEditingController(text: door?.level ?? '');
    _doorGroup = TextEditingController(text: door?.doorGroup ?? '');
    _locationType = door == null
        ? 'mall'
        : (door.locationType == 'mall' || door.locationType == 'hyper'
            ? door.locationType
            : door.effectiveLocationType);
    _active = door?.active ?? true;
  }

  @override
  void dispose() {
    _doorId.dispose();
    _qrId.dispose();
    _location.dispose();
    _zone.dispose();
    _level.dispose();
    _doorGroup.dispose();
    super.dispose();
  }

  Future<void> _confirmDeactivation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.28),
      builder: (_) => BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.88),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          contentPadding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 64, height: 64, decoration: const BoxDecoration(color: AppColors.closedSoft, shape: BoxShape.circle), child: const Icon(Icons.warning_amber_rounded, size: 34, color: AppColors.danger)),
            const SizedBox(height: 16),
            const Text('Deactivate door?', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('This door will no longer be available for opening or closing.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, false), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), side: const BorderSide(color: AppColors.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Cancel'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: () => Navigator.pop(context, true), style: FilledButton.styleFrom(backgroundColor: AppColors.danger, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Deactivate'))),
            ]),
          ]),
        ),
      ),
    );
    if (confirmed == true && mounted) setState(() => _active = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw Exception('Authentication required');

        final firestore = FirebaseFirestore.instance;
        final qrId = _qrId.text.trim();

        if (widget.door == null) {
          final indexRef = firestore.collection('door_qr_index').doc(qrId);
          final indexSnapshot = await transaction.get(indexRef);
          if (indexSnapshot.exists) {
            throw Exception('QR ID already exists');
          }

          final doorRef = firestore.collection('doors').doc(qrId);
          final auditRef = firestore.collection('door_admin_audit').doc();
          final now = FieldValue.serverTimestamp();

          transaction.set(indexRef, {
            'door_id': doorRef.id,
            'qr_id': qrId,
            'active': _active,
          });
          transaction.set(doorRef, {
            'qr_id': qrId,
            'door_id': _doorId.text.trim(),
            'location': _location.text.trim(),
            'zone': _zone.text.trim(),
            'location_type': _locationType,
            'level': _level.text.trim(),
            'door_group': _doorGroup.text.trim(),
            'status': 'closed',
            'active': _active,
            'imported_at': now,
            'last_admin_audit_id': auditRef.id,
          });
          transaction.set(auditRef, {
            'admin_uid': user.uid,
            'timestamp': now,
            'action': 'create_door',
            'door_id': doorRef.id,
            'qr_id': qrId,
            'changed_fields': {
              'door_id': _doorId.text.trim(),
              'location': _location.text.trim(),
              'zone': _zone.text.trim(),
              'location_type': _locationType,
              'level': _level.text.trim(),
              'door_group': _doorGroup.text.trim(),
              'active': _active,
            },
          });
        } else {
          final oldDoor = widget.door!;
          final doorRef = firestore.collection('doors').doc(oldDoor.documentId);
          final doorSnapshot = await transaction.get(doorRef);
          if (!doorSnapshot.exists) throw Exception('Door no longer exists');

          if (qrId != oldDoor.qrId) {
            final newIndexRef = firestore.collection('door_qr_index').doc(qrId);
            final newIndex = await transaction.get(newIndexRef);
            if (newIndex.exists) throw Exception('QR ID already exists');

            final oldIndexRef =
                firestore.collection('door_qr_index').doc(oldDoor.qrId);
            transaction.delete(oldIndexRef);
            transaction.set(newIndexRef, {
              'door_id': oldDoor.documentId,
              'qr_id': qrId,
              'active': _active,
            });
          } else {
            final indexRef =
                firestore.collection('door_qr_index').doc(oldDoor.qrId);
            transaction.set(indexRef, {
              'door_id': oldDoor.documentId,
              'qr_id': qrId,
              'active': _active,
            });
          }

          final auditRef = firestore.collection('door_admin_audit').doc();
          transaction.update(doorRef, {
            'qr_id': qrId,
            'door_id': _doorId.text.trim(),
            'location': _location.text.trim(),
            'zone': _zone.text.trim(),
            'location_type': _locationType,
            'level': _level.text.trim(),
            'door_group': _doorGroup.text.trim(),
            'active': _active,
            'last_admin_audit_id': auditRef.id,
          });
          transaction.set(auditRef, {
            'admin_uid': user.uid,
            'timestamp': FieldValue.serverTimestamp(),
            'action': 'update_door',
            'door_id': oldDoor.documentId,
            'qr_id': qrId,
            'changed_fields': {
              'qr_id': {'before': oldDoor.qrId, 'after': qrId},
              'door_id': {'before': oldDoor.doorId, 'after': _doorId.text.trim()},
              'location': {'before': oldDoor.location, 'after': _location.text.trim()},
              'zone': {'before': oldDoor.zone, 'after': _zone.text.trim()},
              'location_type': {
                'before': oldDoor.locationType,
                'after': _locationType,
              },
              'level': {'before': oldDoor.level, 'after': _level.text.trim()},
              'door_group': {
                'before': oldDoor.doorGroup,
                'after': _doorGroup.text.trim(),
              },
              'active': {'before': oldDoor.active, 'after': _active},
            },
          });
        }
      });

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Door saved successfully')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseException && error.code == 'permission-denied'
          ? 'Permission denied. Confirm this account is the active SSC DoorGuard administrator, then retry.'
          : error.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.door != null;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF8F7FC), Color(0xFFEFF4FB), Color(0xFFF8EFF4)]), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(padding: EdgeInsets.only(left: 16, right: 16, top: 10, bottom: MediaQuery.viewInsetsOf(context).bottom + 16), child: Form(key: _formKey, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 44, height: 5, margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(999))),
        Text(isEdit ? 'Edit Door' : 'Add Door', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Flexible(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Door Information', style: TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Row(children: [Expanded(child: _LocationTypeButton(label: 'Mall', selected: _locationType == 'mall', icon: Icons.storefront_rounded, onTap: () => setState(() => _locationType = 'mall'))), const SizedBox(width: 10), Expanded(child: _LocationTypeButton(label: 'Hyper', selected: _locationType == 'hyper', icon: Icons.local_mall_rounded, onTap: () => setState(() => _locationType = 'hyper')))]),
          const SizedBox(height: 10),
          TextFormField(controller: _doorId, decoration: const InputDecoration(labelText: 'Door ID'), validator: (value) => value == null || value.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _qrId, decoration: const InputDecoration(labelText: 'QR ID'), validator: (value) => value == null || value.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _location, decoration: const InputDecoration(labelText: 'Location'), validator: (value) => value == null || value.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 16),
          const Text('Details', style: TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          TextFormField(controller: _zone, decoration: const InputDecoration(labelText: 'Zone'), validator: (value) => value == null || value.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _level, decoration: const InputDecoration(labelText: 'Level')),
          const SizedBox(height: 10),
          TextFormField(controller: _doorGroup, decoration: const InputDecoration(labelText: 'Door Group')),
          const SizedBox(height: 8),
          GlassCard(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active', style: TextStyle(fontWeight: FontWeight.w800)), value: _active, onChanged: (value) async { if (!value && widget.door != null) { await _confirmDeactivation(); } else { setState(() => _active = value); } })),
        ]))),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: OutlinedButton(onPressed: _saving ? null : () => Navigator.pop(context), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), side: const BorderSide(color: AppColors.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Cancel'))), const SizedBox(width: 10), Expanded(child: Container(decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.navy, AppColors.blue]), borderRadius: BorderRadius.circular(16)), child: FilledButton(onPressed: _saving ? null : _save, style: FilledButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(isEdit ? 'Update' : 'Save'))))]),
      ]))),
    );
  }
}

class _LocationTypeButton extends StatelessWidget {
  const _LocationTypeButton({required this.label, required this.selected, required this.icon, required this.onTap});
  final String label;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          gradient: selected ? const LinearGradient(colors: [AppColors.lavender, AppColors.ice]) : null,
          color: selected ? null : Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? Colors.white : AppColors.border),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: selected ? AppColors.navyDark : AppColors.muted), const SizedBox(width: 8), Text(label, style: TextStyle(fontWeight: FontWeight.w900, color: selected ? AppColors.navyDark : AppColors.muted))]),
      ),
    );
  }
}
