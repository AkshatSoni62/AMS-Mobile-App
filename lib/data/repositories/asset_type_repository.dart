import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/asset_type.dart';
import '../models/attribute_def.dart';
import '../models/person_ref.dart';

/// All Firestore work for asset types.
/// They live INSIDE an organization: organizations/{orgId}/assetTypes
class AssetTypeRepository {
  AssetTypeRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // Shortcut to this organization's assetTypes collection.
  CollectionReference<Map<String, dynamic>> _col(String orgId) => _db
      .collection(Collections.organizations)
      .doc(orgId)
      .collection('assetTypes');

  /// Live list of ALL asset types of one organization (A to Z).
  /// The screens pick the ones they need (for example one category).
  Stream<List<AssetType>> watchTypes(String orgId) {
    return _col(orgId).snapshots().map((snap) {
      final list = snap.docs.map(AssetType.fromDoc).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Makes a new, unused document id for an asset type (nothing is saved yet).
  String newTypeId(String orgId) => _col(orgId).doc().id;

  /// Adds a new asset type (it starts with no custom attributes).
  /// If [typeId] is null, Firestore makes the id itself.
  Future<void> createType({
    required String orgId,
    String? typeId,
    required String categoryId,
    required String name,
    required PersonRef createdBy,
  }) {
    return _col(orgId).doc(typeId).set({
      'categoryId': categoryId,
      'name': name,
      'customAttributes': <Map<String, dynamic>>[],
      'status': 'active',
      'createdBy': createdBy.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Saves the full list of custom attributes of a type.
  Future<void> saveAttributes(
      String orgId,
      String typeId,
      List<AttributeDef> attributes,
      ) {
    return _col(orgId).doc(typeId).update({
      'customAttributes': attributes.map((a) => a.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String orgId, String typeId, String status) {
    return _col(orgId)
        .doc(typeId)
        .update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});
  }
}