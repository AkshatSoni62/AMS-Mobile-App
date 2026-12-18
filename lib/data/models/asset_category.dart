import 'package:cloud_firestore/cloud_firestore.dart';

import 'attribute_def.dart';

class SuggestedType {
  const SuggestedType({required this.id, required this.name});

  final String id;
  final String name;

  factory SuggestedType.fromMap(Map<String, dynamic> map) => SuggestedType(
        id: (map['id'] ?? '') as String,
        name: (map['name'] ?? '') as String,
      );

  Map<String, dynamic> toMap() => {'id': id, 'name': name};
}

class AssetCategory {
  const AssetCategory({
    required this.id,
    required this.name,
    this.description,
    required this.status,
    required this.attributes,
    required this.suggestedTypes,
    this.scope = 'global', // NEW
    this.orgId, // NEW
  });

  final String id;
  final String name;
  final String? description;
  final String status; // active | inactive
  final List<AttributeDef> attributes;
  final List<SuggestedType> suggestedTypes;
  final String scope; // NEW: "global" (all organizations) or "org" (one only)
  final String? orgId; // NEW: null for global, the organization id for "org"

  bool get isActive => status == 'active';
  bool get isGlobal => scope == 'global'; // NEW

  factory AssetCategory.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AssetCategory(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      description: d['description'] as String?,
      status: (d['status'] ?? 'active') as String,
      attributes: ((d['attributes'] ?? const []) as List)
          .map((e) => AttributeDef.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      suggestedTypes: ((d['suggestedTypes'] ?? const []) as List)
          .map((e) => SuggestedType.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      scope: (d['scope'] ?? 'global') as String, // NEW (missing = global)
      orgId: d['orgId'] as String?, // NEW
    );
  }
}
