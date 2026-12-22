import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';

/// Firestore work for the dashboard (read only).
/// It only reads the "status" of every document, so it does not need
/// any model class.
class DashboardRepository {
  DashboardRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Live list of the status of every document in
  /// organizations/{orgId}/{collection}   (assets, requests, issues).
  Stream<List<String>> watchStatuses(String orgId, String collection) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection(collection)
        .snapshots()
        .map(
          (snap) => snap.docs
          .map((doc) => (doc.data()['status'] ?? '') as String)
          .toList(),
    );
  }
}