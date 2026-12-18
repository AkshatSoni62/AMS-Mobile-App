import 'package:cloud_firestore/cloud_firestore.dart';

import 'attribute_def.dart';
import 'person_ref.dart';

/// One document of organizations/{orgId}/assetTypes/{typeId}.
/// Example: "Monitor" inside the category "IT Equipment".
class AssetType {
  const AssetType({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.source,
    required this.customAttributes,
    required this.status,
    this.createdBy,
  });

  final String id;
  final String categoryId; // which category this type belongs to
  final String name;
  final String source; // "suggested" (picked from the category) or "custom"
  final List<AttributeDef> customAttributes; // the organization's own fields
  final String status; // active | inactive
  final PersonRef? createdBy;

  bool get isActive => status == 'active';
  bool get isSuggested => source == 'suggested';

  factory AssetType.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AssetType(
      id: doc.id,
      categoryId: (d['categoryId'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      source: (d['source'] ?? 'custom') as String,
      customAttributes: ((d['customAttributes'] ?? const []) as List)
          .map((e) => AttributeDef.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      status: (d['status'] ?? 'active') as String,
      createdBy: d['createdBy'] is Map
          ? PersonRef.fromMap(Map<String, dynamic>.from(d['createdBy'] as Map))
          : null,
    );
  }
}
