import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/asset_category.dart';
import '../models/attribute_def.dart';
import '../models/person_ref.dart';

/// All Firestore work for categories.
/// One collection ("assetCategories") holds two kinds of categories:
///   scope = "global"  -> made by the Super Admin, visible to every organization
///   scope = "org"     -> made by an Org Admin, visible only to that organization
class CategoryRepository {
  CategoryRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('assetCategories');

  // Sorts a list of categories by name (A to Z).
  void _sortByName(List<AssetCategory> list) {
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Live list of GLOBAL categories.
  /// Used by the Super Admin, and shown (read-only) to Org Admins.
  Stream<List<AssetCategory>> watchCategories() {
    return _col.where('scope', isEqualTo: 'global').snapshots().map((snap) {
      final list = snap.docs.map(AssetCategory.fromDoc).toList();
      _sortByName(list);
      return list;
    });
  }

  /// Live list of the categories that belong to ONE organization.
  /// We filter on BOTH scope and orgId, because the security rules
  /// need to see both filters to allow this query.
  Stream<List<AssetCategory>> watchOrgCategories(String orgId) {
    return _col
        .where('scope', isEqualTo: 'org')
        .where('orgId', isEqualTo: orgId)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(AssetCategory.fromDoc).toList();
      _sortByName(list);
      return list;
    });
  }

  /// Live list of ALL organization categories (every org).
  /// Used by the Super Admin to see what each organization created.
  Stream<List<AssetCategory>> watchAllOrgCategories() {
    return _col.where('scope', isEqualTo: 'org').snapshots().map((snap) {
      final list = snap.docs.map(AssetCategory.fromDoc).toList();
      _sortByName(list);
      return list;
    });
  }

  /// Creates a category.
  ///  - orgId not given (null) -> a GLOBAL category (Super Admin)
  ///  - orgId given            -> an ORGANIZATION category (Org Admin)
  Future<void> create({
    String? orgId,
    required String name,
    required String description,
    required List<AttributeDef> attributes,
    required List<SuggestedType> suggestedTypes,
    required PersonRef createdBy,
  }) {
    return _col.doc().set({
      'name': name,
      'description': description,
      'attributes': attributes.map((a) => a.toMap()).toList(),
      'suggestedTypes': suggestedTypes.map((t) => t.toMap()).toList(),
      // scope is worked out from orgId: no orgId = global, else org
      'scope': orgId == null ? 'global' : 'org',
      'orgId': orgId,
      'status': 'active',
      'createdBy': createdBy.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(String id, {
    required String name,
    required String description,
    required List<AttributeDef> attributes,
    required List<SuggestedType> suggestedTypes,
  }) {
    return _col.doc(id).update({
      'name': name,
      'description': description,
      'attributes': attributes.map((a) => a.toMap()).toList(),
      'suggestedTypes': suggestedTypes.map((t) => t.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String id, String status) {
    return _col.doc(id).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
