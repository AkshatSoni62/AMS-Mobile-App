import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of organizations/{orgId}/assets/{assetId}.
class Asset {
  const Asset({
    required this.id,
    required this.assetCode,
    required this.name,
    required this.categoryId,
    required this.typeId,
    required this.values,
    required this.status,
    required this.isGeneral,
    this.location,
    this.imageUrl,
    this.assignedTo,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String assetCode; // e.g. AST-0001
  final String name;
  final String categoryId;
  final String typeId;
  final Map<String, dynamic> values; // attribute id -> value
  final String status; // available | allocated | underMaintenance | retired
  final bool isGeneral; // true = cannot be assigned to a person
  final String? location;
  final String? imageUrl;
  final PersonRef? assignedTo; // null when nobody holds it
  final PersonRef? createdBy; // "registered by"
  final DateTime? createdAt; // "registered on"

  bool get isAssigned => assignedTo != null;

  factory Asset.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Asset(
      id: doc.id,
      assetCode: (d['assetCode'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      categoryId: (d['categoryId'] ?? '') as String,
      typeId: (d['typeId'] ?? '') as String,
      values: Map<String, dynamic>.from((d['values'] ?? const {}) as Map),
      status: (d['status'] ?? 'available') as String,
      isGeneral: d['isGeneral'] == true,
      location: d['location'] as String?,
      imageUrl: d['imageUrl'] as String?,
      assignedTo: d['assignedTo'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['assignedTo'] as Map))
          : null,
      createdBy: d['createdBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['createdBy'] as Map))
          : null,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
