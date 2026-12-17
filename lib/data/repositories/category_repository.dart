import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/asset_category.dart';
import '../models/attribute_def.dart';
import '../models/person_ref.dart';

class CategoryRepository {
  CategoryRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('assetCategories');

  /// Live list of global categories, sorted by name.
  Stream<List<AssetCategory>> watchCategories() {
    return _col
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(AssetCategory.fromDoc).toList());
  }

  Future<void> create({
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
      'status': 'active',
      'createdBy': createdBy.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(
    String id, {
    required String name,
    required String description,
    required List<AttributeDef> attributes,
    required List<SuggestedType> suggestedTypes,
  }) {
    return _col.doc(id).update({ 'name': name,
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
