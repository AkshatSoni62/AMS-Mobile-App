import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/asset.dart';
import '../models/issue.dart';
import '../models/person_ref.dart';

/// Firestore work for issues: organizations/{orgId}/issues
class IssueRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Live list of all issues of one organization (newest first).
  Stream<List<Issue>> watchIssues(String orgId) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('issues')
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Issue.fromDoc).toList();
      // Newest first. A row still saving has no date: keep it on top.
      list.sort((a, b) {
        final DateTime aDate = a.createdAt ?? DateTime.now();
        final DateTime bDate = b.createdAt ?? DateTime.now();
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  /// Live list of the issues reported by ONE person (newest first).
  /// An employee may only read his own issues, so the query MUST filter
  /// on createdBy.uid (rules are not filters).
  Stream<List<Issue>> watchMyIssues(String orgId, String uid) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('issues')
        .where('createdBy.uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Issue.fromDoc).toList();
      list.sort((a, b) {
        final DateTime aDate = a.createdAt ?? DateTime.now();
        final DateTime bDate = b.createdAt ?? DateTime.now();
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }
  Future<void> saveRemark(String orgId, String issueId, String remark) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('issues')
        .doc(issueId)
        .update({'remark': remark});
  }
  /// Someone reports a problem on an asset that is assigned to him.
  /// It starts as "awaitingInspection" and nobody handles it yet.
  Future<void> createIssue({
    required String orgId,
    required Asset asset,
    required String issueCategory, // hardware | software | physicalDamage | notWorking | other
    required String description,
    String? imageUrl,
    required PersonRef by,
  }) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('issues')
        .add({
      'issueCategory': issueCategory,
      'status': 'awaitingInspection',
      'description': description,
      if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
      'assetId': asset.id,
      'assetName': asset.name,
      'assetCode': asset.assetCode,
      'createdBy': by.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Staff changes the status of an issue. The person who does it becomes
  /// the handler.
  Future<void> setStatus({
    required String orgId,
    required String issueId,
    required String status, // underReview | inProgress | resolved
    required PersonRef by,
  }) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('issues')
        .doc(issueId)
        .update({
      'status': status,
      'handledBy': by.toMap(),
      'handledAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
