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
    required this.lastHistoryId,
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
  final String lastHistoryId;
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
      lastHistoryId: data['last_history_id'] as String? ?? '',
      importedAt: data['imported_at'] is Timestamp
          ? data['imported_at'] as Timestamp
          : null,
    );
  }

  bool get isOpened => status == 'opened';

  static List<DoorModel> openedForLocationType(
    Iterable<DoorModel> doors,
    String locationType,
  ) {
    final normalized = locationType.toLowerCase();
    return doors
        .where((door) => door.isOpened && door.active)
        .where((door) => door.effectiveLocationType == normalized)
        .toList();
  }

  static Map<String, List<DoorModel>> groupOpenedByLocationType(
    Iterable<DoorModel> doors,
  ) {
    final opened = doors.where((door) => door.isOpened && door.active).toList();
    return {
      'MALL': openedForLocationType(opened, 'mall'),
      'HYPER': openedForLocationType(opened, 'hyper'),
    };
  }

  static const Set<String> approvedHyperQrIds = {
    'SSC-D0022',
    'SSC-D0023',
    'SSC-D0024',
    'SSC-D0025',
    'SSC-D0026',
    'SSC-D0027',
    'SSC-D0028',
    'SSC-D0029',
    'SSC-D0030',
    'SSC-D0031',
    'SSC-D0032',
    'SSC-D0042',
    'SSC-D0043',
    'SSC-D0044',
    'SSC-D0045',
    'SSC-D0046',
    'SSC-D0047',
    'SSC-D0048',
    'SSC-D0075',
    'SSC-D0076',
    'SSC-D0077',
    'SSC-D0078',
    'SSC-D0079',
    'SSC-D0080',
    'SSC-D0081',
    'SSC-D0082',
    'SSC-D0083',
    'SSC-D0084',
  };

  String get effectiveLocationType {
    // QR-ID mappings are stable application-level classification rules. Apply
    // them before Firestore's location_type fallback so stale/conflicting
    // legacy values cannot move an approved HYPER door into MALL.
    if (approvedHyperQrIds.contains(qrId)) return 'hyper';

    final normalized = locationType.trim().toLowerCase();
    if (normalized == 'mall' || normalized == 'hyper') return normalized;
    return 'mall';
  }

  bool get isHyper => effectiveLocationType == 'hyper';
  bool get isMall => effectiveLocationType == 'mall';
  bool get hasValidLocationType => isHyper || isMall;
}
