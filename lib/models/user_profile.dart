import 'package:cloud_firestore/cloud_firestore.dart';

const standardApplicationRole = 'admin';
const pcAdminApplicationRole = 'pc_admin';

String normalizeApplicationRole(Object? value) {
  if (value is! String) return '';

  final role = value.trim().toLowerCase();
  if (role == pcAdminApplicationRole) return pcAdminApplicationRole;
  if (role == standardApplicationRole) return standardApplicationRole;

  // Temporary compatibility mapping for existing legacy standard users.
  // Staff/leader roles are normalized to admin but are not valid role values.
  if (role == 'staff' || role == 'leader') return standardApplicationRole;
  return '';
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.badge,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  final String uid;
  final String name;
  final String badge;
  final String role;
  final bool active;
  final Timestamp? createdAt;

  factory UserProfile.fromFirestore(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: uid,
      name: data['name'] as String? ?? '',
      badge: data['badge'] as String? ?? '',
      role: normalizeApplicationRole(data['role']),
      active: data['active'] as bool? ?? false,
      createdAt: data['created_at'] is Timestamp
          ? data['created_at'] as Timestamp
          : null,
    );
  }

  bool get isStandardAdminRole => role == standardApplicationRole;
  bool get isPcAdminRole => role == pcAdminApplicationRole;
  bool get hasValidRole => isStandardAdminRole || isPcAdminRole;
}
