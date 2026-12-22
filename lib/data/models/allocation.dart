import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of organizations/{orgId}/allocations/{allocationId}.
/// One row of an asset's history: "who had this asset, and when".
class Allocation {
  const Allocation({
    required this.id,
    required this.assetId,
    required this.assignedTo,
    required this.type,
    required this.status,
    this.createdBy,
    this.createdAt,
    this.returnedBy,
    this.returnedAt,
    this.remark,
  });

  final String id;
  final String assetId;
  final PersonRef assignedTo; // who got the asset
  final String type; // assign | transfer
  final String status; // active (still has it) | returned
  final PersonRef? createdBy; // who gave it
  final DateTime? createdAt; // when it was given
  final PersonRef? returnedBy; // who took it back
  final DateTime? returnedAt;
  final String? remark;

  bool get isActive => status == 'active';

  // Reads a Firestore date (it is null for a moment after saving).
  static DateTime? _date(dynamic value) =>
      value is Timestamp ? value.toDate() : null;

  // Reads a Person map (or null).
  static PersonRef? _person(dynamic value) => value is Map
      ? PersonRef.fromMap(Map<String, dynamic>.from(value))
      : null;

  factory Allocation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Allocation(
      id: doc.id,
      assetId: (d['assetId'] ?? '') as String,
      assignedTo:
          _person(d['assignedTo']) ??
          const PersonRef(uid: '', name: 'Unknown', role: ''),
      type: (d['type'] ?? 'assign') as String,
      status: (d['status'] ?? 'active') as String,
      createdBy: _person(d['createdBy']),
      createdAt: _date(d['createdAt']),
      returnedBy: _person(d['returnedBy']),
      returnedAt: _date(d['returnedAt']),
      remark: d['remark'] as String?,
    );
  }
}
