import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/allocation.dart';
import '../models/asset.dart';
import '../models/person_ref.dart';

/// One page of assets (used by "load more" lists).
class AssetPage {
  const AssetPage({
    required this.assets,
    required this.lastDoc,
    required this.hasMore,
  });

  final List<Asset> assets;

  /// The last document of this page. Give it back to get the NEXT page.
  final DocumentSnapshot<Map<String, dynamic>>? lastDoc;

  /// false when there are no more pages.
  final bool hasMore;
}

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

  CollectionReference<Map<String, dynamic>> _allocations(String orgId) =>
      _org(orgId).collection('allocations');

  /// Live list of all assets of one organization (newest code first).
  Stream<List<Asset>> watchAssets(String orgId) {
    return _assets(orgId).snapshots().map((snap) {
      final list = snap.docs.map(Asset.fromDoc).toList();
      list.sort((a, b) => b.assetCode.compareTo(a.assetCode));
      return list;
    });
  }

  /// Live list of all allocations (asset history) of one organization.
  /// Newest first. The details screen picks the rows of one asset.
  Stream<List<Allocation>> watchAllocations(String orgId) {
    return _allocations(orgId).snapshots().map((snap) {
      final list = snap.docs.map(Allocation.fromDoc).toList();
      // Newest first. A row still saving has no date: keep it on top.
      list.sort((a, b) {
        final DateTime aDate = a.createdAt ?? DateTime.now();
        final DateTime bDate = b.createdAt ?? DateTime.now();
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  /// Live list of the assets held by ONE person (the employee's "My Assets").
  /// An employee may only read his own assets, so the query MUST have
  /// the filter on assignedTo.uid (rules are not filters).
  Stream<List<Asset>> watchMyAssets(String orgId, String uid) {
    return _assets(orgId)
        .where('assignedTo.uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Asset.fromDoc).toList();
      list.sort((a, b) => b.assetCode.compareTo(a.assetCode));
      return list;
    });
  }

  /// Live list of the allocation rows of ONE person (newest first).
  /// Same reason: an employee may only read rows where he is the assignee.
  Stream<List<Allocation>> watchMyAllocations(String orgId, String uid) {
    return _allocations(orgId)
        .where('assignedTo.uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Allocation.fromDoc).toList();
      // Newest first. A row still saving has no date: keep it on top.
      list.sort((a, b) {
        final DateTime aDate = a.createdAt ?? DateTime.now();
        final DateTime bDate = b.createdAt ?? DateTime.now();
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  /// ONE page of the assets an employee may request:
  /// status "available" and not general.
  /// Both filters are needed, because the rules only let an employee read
  /// such assets (rules are not filters).
  /// [after] = the lastDoc  of the previous page (null = first page).
  /// [typeId] = only this asset type (null = all types).
  Future<AssetPage> getAvailableAssetsPage(
    String orgId, {
    required int limit,
    DocumentSnapshot<Map<String, dynamic>>? after,
    String? typeId,
    String? categoryId,
  }) async {
    Query<Map<String, dynamic>> query = _assets(orgId)
        .where('status', isEqualTo: 'available')
        .where('isGeneral', isEqualTo: false);
    if (typeId != null) {
      query = query.where('typeId', isEqualTo: typeId);
    }
    if (categoryId != null) {
      query = query.where('categoryId', isEqualTo: categoryId);
    }
    query = query.limit(limit);
    if (after != null) {
      query = query.startAfterDocument(after);
    }

    final snap = await query.get();
    final list = snap.docs.map(Asset.fromDoc).toList();
    list.sort((a, b) => a.assetCode.compareTo(b.assetCode));

    return AssetPage(
      assets: list,
      lastDoc: snap.docs.isEmpty ? after : snap.docs.last,
      hasMore: snap.docs.length == limit, // a full page: maybe more
    );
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
    String? imageUrl,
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
        if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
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

  /// Saves the edited details of an asset.
  /// (Category, type and code can't be changed.)
  Future<void> updateDetails({
    required String orgId,
    required String assetId,
    required String name,
    required String categoryId,
    required String typeId,
    required String location,
    required Map<String, dynamic> values,
    required bool isGeneral,
    String? imageUrl,
  }) {
    return _assets(orgId).doc(assetId).update({
      'name': name,
      'categoryId': categoryId,
      'typeId': typeId,
      'location': location,
      'values': values,
      'isGeneral': isGeneral,
      if (imageUrl != null) 'imageUrl': imageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Changes the status of an asset that nobody holds:
  /// available | underMaintenance | retired
  Future<void> setStatus(String orgId, String assetId, String status) {
    return _assets(orgId).doc(assetId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes an asset (the screen only offers it when the asset is
  /// available and nobody holds it; the rules check this again).
  Future<void> deleteAsset(String orgId, String assetId) {
    return _assets(orgId).doc(assetId).delete();
  }

  /// Gives an available asset to a person.
  /// A BATCH saves both changes together (all or nothing):
  ///  1. the asset gets assignedTo + status "allocated"
  ///  2. a new allocation row (the history)
  Future<void> assign({
    required String orgId,
    required Asset asset,
    required PersonRef to,
    required PersonRef by,
  }) {
    final batch = _db.batch();

    batch.update(_assets(orgId).doc(asset.id), {
      'assignedTo': to.toMap(),
      'status': 'allocated',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_allocations(orgId).doc(), _newRow(asset, to, by, 'assign'));

    return batch.commit();
  }

  /// Moves an asset from its holder to another person. One BATCH:
  ///  1. close the old allocation row (status "returned")
  ///  2. open a new allocation row of type "transfer"
  ///  3. the asset gets the new assignedTo
  Future<void> transfer({
    required String orgId,
    required Asset asset,
    required PersonRef to,
    required PersonRef by,
  }) async {
    final oldRows = await _openRows(orgId, asset.id);
    final batch = _db.batch();

    for (final row in oldRows) {
      batch.update(row.reference, _closeRow(by, 'Transferred to ${to.name}'));
    }
    batch.set(_allocations(orgId).doc(), _newRow(asset, to, by, 'transfer'));
    batch.update(_assets(orgId).doc(asset.id), {
      'assignedTo': to.toMap(),
      'status': 'allocated',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return batch.commit();
  }

  /// Takes an asset back from its holder. One BATCH:
  ///  1. close the allocation row (with the remark)
  ///  2. the asset gets assignedTo = null and the chosen status
  ///     ("available" or "underMaintenance")
  Future<void> returnAsset({
    required String orgId,
    required Asset asset,
    required PersonRef by,
    required String nextStatus,
    required String remark,
    String? requestId, // set when this closes an employee's return request
  }) async {
    final oldRows = await _openRows(orgId, asset.id);
    final batch = _db.batch();

    for (final row in oldRows) {
      batch.update(row.reference, _closeRow(by, remark));
    }
    if (requestId != null) {
      batch.update(_db.collection('organizations').doc(orgId).collection('requests').doc(requestId), {
        'status': 'returned',
        'handledBy': by.toMap(),
        'handledAt': FieldValue.serverTimestamp(),
        'remark': remark,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.update(_assets(orgId).doc(asset.id), {
      'assignedTo': null, // written on purpose: nobody holds it now
      'status': nextStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return batch.commit();
  }

  // ---------- small helpers ----------

  // The allocation rows of an asset that are still "active".
  // (Normally there is only one.)
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _openRows(
    String orgId,
    String assetId,
  ) async {
    final snap = await _allocations(orgId)
        .where('assetId', isEqualTo: assetId)
        .where('status', isEqualTo: 'active')
        .get();
    return snap.docs;
  }

  // The data of a new allocation row. type = "assign" or "transfer".
  Map<String, dynamic> _newRow(
    Asset asset,
    PersonRef to,
    PersonRef by,
    String type,
  ) {
    return {
      'assetId': asset.id,
      'assetName': asset.name,
      'assetCode': asset.assetCode,
      'assignedTo': to.toMap(),
      'type': type,
      'status': 'active',
      'createdBy': by.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  // The fields that close an allocation row.
  Map<String, dynamic> _closeRow(PersonRef by, String remark) {
    return {
      'status': 'returned',
      'returnedBy': by.toMap(),
      'returnedAt': FieldValue.serverTimestamp(),
      if (remark.isNotEmpty) 'remark': remark,
    };
  }
}
