import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of organizations/{orgId}/requests/{requestId}.
/// (Named AssetRequest so it is not mixed up with other "Request" classes.)
class AssetRequest {
  const AssetRequest({
    required this.id,
    required this.type,
    required this.status,
    required this.description,
    required this.assetId,
    required this.assetName,
    required this.assetCode,
    this.createdBy,
    this.handledBy,
    this.createdAt,
  });

  final String id;
  final String type; // new | return
  final String status; // pending | approved | rejected | returned
  final String description; // the reason written by the employee
  final String assetId;
  final String assetName;
  final String assetCode;
  final PersonRef? createdBy; // the employee
  final PersonRef? handledBy; // who approved / rejected
  final DateTime? createdAt;

  bool get isPending => status == 'pending';

  factory AssetRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AssetRequest(
      id: doc.id,
      type: (d['type'] ?? 'new') as String,
      status: (d['status'] ?? 'pending') as String,
      description: (d['description'] ?? '') as String,
      assetId: (d['assetId'] ?? '') as String,
      assetName: (d['assetName'] ?? '') as String,
      assetCode: (d['assetCode'] ?? '') as String,
      createdBy: d['createdBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['createdBy'] as Map))
          : null,
      handledBy: d['handledBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['handledBy'] as Map))
          : null,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
