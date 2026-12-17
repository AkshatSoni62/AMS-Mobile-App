import 'package:cloud_firestore/cloud_firestore.dart';

/// One document of organizations/{orgId}.
class Organization {
  const Organization({
    required this.id,
    required this.orgCode,
    required this.name,
    required this.contactEmail,
    required this.contactNumber,
    required this.address,
    required this.status,
  });

  final String id; // Firestore document id
  final String orgCode; // readable code, e.g. ORG-002
  final String name;
  final String contactEmail;
  final String contactNumber;
  final String address;
  final String status; // active | inactive

  bool get isActive => status == 'active';

  factory Organization.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Organization(
      id: doc.id,
      orgCode: (d['orgCode'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      contactEmail: (d['contactEmail'] ?? '') as String,
      contactNumber: (d['contactNumber'] ?? '') as String,
      address: (d['address'] ?? '') as String,
      status: (d['status'] ?? 'active') as String,
    );
  }
}
