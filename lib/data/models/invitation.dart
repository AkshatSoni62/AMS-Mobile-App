import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of invitations/{orgId}_{uid}.
/// Created when an existing user is invited to another organization.
class Invitation {
  const Invitation({
    required this.id,
    required this.orgId,
    required this.orgName,
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.role,
    required this.department,
    required this.designation,
    required this.status,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String orgId;
  final String orgName;
  final String uid;
  final String email;
  final String name;
  final String phone;
  final String role; // Roles.employee | Roles.assetManager
  final String department;
  final String designation;
  final String status; // pending | accepted
  final PersonRef? createdBy;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  factory Invitation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Invitation(
      id: doc.id,
      orgId: (d['orgId'] ?? '') as String,
      orgName: (d['orgName'] ?? '') as String,
      uid: (d['uid'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      phone: (d['phone'] ?? '') as String,
      role: (d['role'] ?? '') as String,
      department: (d['department'] ?? '') as String,
      designation: (d['designation'] ?? '') as String,
      status: (d['status'] ?? 'pending') as String,
      createdBy: d['createdBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['createdBy'] as Map))
          : null,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
