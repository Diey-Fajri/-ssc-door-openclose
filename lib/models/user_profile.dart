import 'package:cloud_firestore/cloud_firestore.dart';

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
      role: data['role'] as String? ?? '',
      active: data['active'] as bool? ?? false,
      createdAt: data['created_at'] is Timestamp
          ? data['created_at'] as Timestamp
          : null,
    );
  }
}
