import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/asset.dart';
import '../models/asset_request.dart';
import '../models/person_ref.dart';

/// Firestore work for requests: organizations/{orgId}/requests
class RequestRepository {
  RequestRepository({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// An employee asks for an available asset. Starts as "pending".
  Future<void> createNewAssetRequest({
    required String orgId,
    required Asset asset,
    required String typeName,
    required String reason,
    required PersonRef by,
  }) {
    return _db
        .collection(Collections.organizations)
        .doc(orgId)
        .collection('requests')
        .add({
          'type': 'new',
          'status': 'pending',
          'description': reason,
          'assetId': asset.id,
          'assetName': asset.name,
          'assetCode': asset.assetCode,
          'categoryId': asset.categoryId,
          'typeId': asset.typeId,
          'typeName': typeName,
          'createdBy': by.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  CollectionReference<Map<String, dynamic>> _requests(String orgId) => _db
      .collection(Collections.organizations)
      .doc(orgId)
      .collection('requests');

  /// Live list of all requests of one organization (newest first).
  Stream<List<AssetRequest>> watchRequests(String orgId) {
    return _requests(orgId).snapshots().map((snap) {
      final list = snap.docs.map(AssetRequest.fromDoc).toList();
      list.sort((a, b) {
        final DateTime aDate = a.createdAt ?? DateTime.now();
        final DateTime bDate = b.createdAt ?? DateTime.now();
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  /// The employee withdraws his own request (the rules allow this only
  /// while it is still "pending").
  Future<void> deleteRequest(String orgId, String requestId) {
    return _requests(orgId).doc(requestId).delete();
  }

  /// Live list of MY requests only. An employee may only read his own,
  /// so the query MUST filter on createdBy.uid (rules are not filters).
  Stream<List<AssetRequest>> watchMyRequests(String orgId, String uid) {
    return _requests(orgId)
        .where('createdBy.uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(AssetRequest.fromDoc).toList();
          list.sort((a, b) {
            final DateTime aDate = a.createdAt ?? DateTime.now();
            final DateTime bDate = b.createdAt ?? DateTime.now();
            return bDate.compareTo(aDate);
          });
          return list;
        });
  }

  /// An employee wants to give an asset back. Starts as "pending".
  Future<void> createReturnRequest({
    required String orgId,
    required Asset asset,
    required String note,
    required PersonRef by,
  }) {
    return _requests(orgId).add({
      'type': 'return',
      'status': 'pending',
      'description': note,
      'assetId': asset.id,
      'assetName': asset.name,
      'assetCode': asset.assetCode,
      'categoryId': asset.categoryId,
      'typeId': asset.typeId,
      'createdBy': by.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Approve = give the asset to the employee. One BATCH:
  ///  1. the asset gets assignedTo + status "allocated"
  ///  2. a new allocation row is written
  ///  3. the request becomes "approved"
  Future<void> approve({
    required String orgId,
    required AssetRequest request,
    required Asset asset,
    required PersonRef by,
  }) {
    final batch = _db.batch();
    final PersonRef to = request.createdBy!;

    batch.update(
      _db
          .collection(Collections.organizations)
          .doc(orgId)
          .collection('assets')
          .doc(asset.id),
      {
        'assignedTo': to.toMap(),
        'status': 'allocated',
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
    batch.set(
      _db
          .collection(Collections.organizations)
          .doc(orgId)
          .collection('allocations')
          .doc(),
      {
        'assetId': asset.id,
        'assetName': asset.name,
        'assetCode': asset.assetCode,
        'assignedTo': to.toMap(),
        'type': 'assign',
        'status': 'active',
        'requestId': request.id,
        'createdBy': by.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
    batch.update(_requests(orgId).doc(request.id), {
      'status': 'approved',
      'handledBy': by.toMap(),
      'handledAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  /// Reject a request. [remark] is the reason (can be empty).
  Future<void> reject({
    required String orgId,
    required String requestId,
    required String remark,
    required PersonRef by,
  }) {
    return _requests(orgId).doc(requestId).update({
      'status': 'rejected',
      'handledBy': by.toMap(),
      'handledAt': FieldValue.serverTimestamp(),
      'remark': remark,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
