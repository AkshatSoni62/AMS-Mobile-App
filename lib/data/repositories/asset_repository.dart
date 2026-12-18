import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/asset.dart';
import '../models/person_ref.dart';

/// All Firestore work for assets.
/// They live INSIDE an organization: organizations/{orgId}/assets
class AssetRepository {
  AssetRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _org(String orgId) =>
      _db.collection(Collections.organizations).doc(orgId);

  CollectionReference<Map<String, dynamic>> _assets(String orgId) =>
      _org(orgId).collection('assets');

  /// Live list of all assets of one organization (newest code first).
  Stream<List<Asset>> watchAssets(String orgId) {
    return _assets(orgId).snapshots().map((snap) {
      final list = snap.docs.map(Asset.fromDoc).toList();
      list.sort((a, b) => b.assetCode.compareTo(a.assetCode));
      return list;
    });
  }

  /// Registers a new asset.
  ///
  /// A TRANSACTION makes these steps happen together (all or nothing):
  ///  1. read the organization's counter  (nextAssetNumber)
  ///  2. make the code AST-0001, AST-0002 ... from that number
  ///  3. save the counter + 1
  ///  4. save the asset
  ///  5. if it is assigned to someone, also save an allocation record
  /// A transaction guarantees two people can never get the same code.
  Future<void> registerAsset({
    required String orgId,
    required String name,
    required String categoryId,
    required String typeId,
    required Map<String, dynamic> values,
    required bool isGeneral,
    required String location,
    required PersonRef createdBy,
    PersonRef? assignedTo, // null = do not assign now
  }) {
    final orgRef = _org(orgId);
    final assetRef = _assets(orgId).doc(); // new id, nothing saved yet
    final allocationRef = orgRef.collection('allocations').doc();

    return _db.runTransaction((transaction) async {
      // 1. read the counter
      final orgSnap = await transaction.get(orgRef);
      final int number = (orgSnap.data()?['nextAssetNumber'] ?? 1) as int;

      // 2. make the code
      final String code = 'AST-${number.toString().padLeft(4, '0')}';

      // 3. move the counter forward
      transaction.update(orgRef, {
        'nextAssetNumber': number + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 4. the asset itself
      transaction.set(assetRef, {
        'assetCode': code,
        'name': name,
        'categoryId': categoryId,
        'typeId': typeId,
        'values': values,
        'status': assignedTo == null ? 'available' : 'allocated',
        'isGeneral': isGeneral,
        if (location.isNotEmpty) 'location': location,
        'assignedTo': assignedTo?.toMap(), // null when not assigned
        'createdBy': createdBy.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 5. the allocation record (only when assigned)
      if (assignedTo != null) {
        transaction.set(allocationRef, {
          'assetId': assetRef.id,
          'assetName': name,
          'assetCode': code,
          'assignedTo': assignedTo.toMap(),
          'type': 'assign',
          'status': 'active',
          'createdBy': createdBy.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}
