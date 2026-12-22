import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of organizations/{orgId}/members/{uid}.
class OrgMember {
  const OrgMember({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.employeeId,
    required this.department,
    required this.designation,
    required this.status,
    required this.hasLoggedIn,
    this.createdBy,
    this.createdAt,
  });

  final String id; // same as the login uid
  final String name;
  final String email;
  final String phone;
  final String role; // assetManager | employee (| orgAdmin)
  final String employeeId; // e.g. MGR-0003
  final String department;
  final String designation;
  final String status; // active | inactive

  /// false until the person signs in to the app for the first time.
  final bool hasLoggedIn;

  final PersonRef? createdBy; // who added this user
  final DateTime? createdAt; // when the user was added

  bool get isActive => status == 'active';

  factory OrgMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return OrgMember(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      phone: (d['phone'] ?? '') as String,
      role: (d['role'] ?? '') as String,
      employeeId: (d['employeeId'] ?? '') as String,
      department: (d['department'] ?? '') as String,
      designation: (d['designation'] ?? '') as String,
      status: (d['status'] ?? 'active') as String,
      // Old members (made before this field existed) count as logged in.
      hasLoggedIn: (d['hasLoggedIn'] ?? true) as bool,
      createdBy: d['createdBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['createdBy'] as Map))
          : null,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
