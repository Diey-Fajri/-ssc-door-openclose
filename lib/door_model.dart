import 'package:cloud_firestore/cloud_firestore.dart';

class DoorModel {
  const DoorModel({
    required this.documentId,
    required this.qrId,
    required this.doorId,
    required this.location,
    required this.zone,
    required this.locationType,
    required this.level,
    required this.doorGroup,
    required this.status,
    required this.active,
    required this.importedAt,
  });

  final String documentId;
  final String qrId;
  final String doorId;
  final String location;
  final String zone;
  final String locationType;
  final String level;
  final String doorGroup;
  final String status;
  final bool active;
  final Timestamp? importedAt;

  factory DoorModel.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};

    return DoorModel(
      documentId: snapshot.id,
      qrId: data['qr_id'] as String? ?? snapshot.id,
      doorId: data['door_id'] as String? ?? '',
      location: data['location'] as String? ?? '',
      zone: data['zone'] as String? ?? '',
      locationType: data['location_type'] as String? ?? '',
      level: data['level'] as String? ?? '',
      doorGroup: data['door_group'] as String? ?? '',
      status: data['status'] as String? ?? 'closed',
      active: data['active'] as bool? ?? false,
      importedAt: data['imported_at'] is Timestamp
          ? data['imported_at'] as Timestamp
          : null,
    );
  }

  bool get isOpened => status == 'opened';
  bool get isHyper => locationType == 'hyper';
  bool get isMall => locationType == 'mall';
  bool get hasValidLocationType => isHyper || isMall;
}
