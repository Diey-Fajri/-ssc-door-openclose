import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'door_model.dart';
import 'reusable_widgets.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    Query<Map<String, dynamic>> query =
        FirebaseFirestore.instance.collection('doors').orderBy('qr_id');
    if (_filter == 'hyper') {
      query = FirebaseFirestore.instance
          .collection('doors')
          .where('location_type', isEqualTo: 'hyper')
          .orderBy('qr_id');
    } else if (_filter == 'mall') {
      query = FirebaseFirestore.instance
          .collection('doors')
          .where('location_type', isEqualTo: 'mall')
          .orderBy('qr_id');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Mode'),
        actions: [
          IconButton(
            tooltip: 'Add door',
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('All')),
                ButtonSegment(value: 'mall', label: Text('Mall')),
                ButtonSegment(value: 'hyper', label: Text('Hyper')),
              ],
              selected: {_filter},
              onSelectionChanged: (value) {
                setState(() => _filter = value.first);
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Unable to load doors',
                    message: snapshot.error.toString(),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final doors = snapshot.data!.docs
                    .map(DoorModel.fromSnapshot)
                    .toList();
                if (doors.isEmpty) {
                  return const EmptyState(
                    icon: Icons.door_front_door_outlined,
                    title: 'No doors found',
                    message: 'Use the Add button to add a door.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: doors.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final door = doors[index];
                    return Card(
                      child: ListTile(
                        title: Text(door.location,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                          '${door.locationType.toUpperCase()}  •  ${door.level.isEmpty ? 'Level not set' : door.level}',
                        ),
                        trailing: StatusBadge(status: door.status, compact: true),
                        onTap: () => _openEditor(context, door: door),
                      ),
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

  Future<void> _openEditor(BuildContext context, {DoorModel? door}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DoorEditorSheet(door: door),
    );
  }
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
    _locationType = door?.locationType ?? 'mall';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.door != null;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Edit Door' : 'Add Door',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _doorId,
                decoration: const InputDecoration(labelText: 'Door ID'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _qrId,
                decoration: const InputDecoration(labelText: 'QR ID'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _location,
                decoration: const InputDecoration(labelText: 'Location'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _zone,
                decoration: const InputDecoration(labelText: 'Zone'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _locationType,
                items: const [
                  DropdownMenuItem(value: 'mall', child: Text('Mall')),
                  DropdownMenuItem(value: 'hyper', child: Text('Hyper')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _locationType = value);
                },
                decoration:
                    const InputDecoration(labelText: 'Location Type'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _level,
                decoration: const InputDecoration(labelText: 'Level'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _doorGroup,
                decoration: const InputDecoration(labelText: 'Door Group'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(isEdit ? 'Save Changes' : 'Add Door'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
