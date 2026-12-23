import 'package:cloud_firestore/cloud_firestore.dart';

import 'person_ref.dart';

/// One document of organizations/{orgId}/issues/{issueId}.
class Issue {
  const Issue({
    required this.id,
    required this.assetId,
    this.assetName = '',
    this.assetCode = '',
    required this.issueCategory,
    required this.status,
    required this.description,
    this.imageUrl,
    this.createdBy,
    this.handledBy,
    this.createdAt,
  });

  final String id;
  final String assetId;
  final String assetName;
  final String assetCode;
  final String issueCategory; // hardware | software | physicalDamage | notWorking | other
  final String status; // awaitingInspection | underReview | inProgress | resolved
  final String description;
  final String? imageUrl;
  final PersonRef? createdBy; // who reported it
  final PersonRef? handledBy; // who manages it (null = nobody yet)
  final DateTime? createdAt;

  // Words to show on the screen.
  String get categoryLabel {
    switch (issueCategory) {
      case 'hardware':
        return 'Hardware';
      case 'software':
        return 'Software';
      case 'physicalDamage':
        return 'Physical damage';
      case 'notWorking':
        return 'Not working';
      default:
        return 'Other';
    }
  }

  String get statusLabel {
    switch (status) {
      case 'awaitingInspection':
        return 'Awaiting inspection';
      case 'underReview':
        return 'Under review';
      case 'inProgress':
        return 'In progress';
      case 'resolved':
        return 'Resolved';
      default:
        return status;
    }
  }

  factory Issue.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Issue(
      id: doc.id,
      assetId: (d['assetId'] ?? '') as String,
      assetName: (d['assetName'] ?? '') as String,
      assetCode: (d['assetCode'] ?? '') as String,
      issueCategory: (d['issueCategory'] ?? 'other') as String,
      status: (d['status'] ?? 'awaitingInspection') as String,
      description: (d['description'] ?? '') as String,
      imageUrl: d['imageUrl'] as String?,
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
