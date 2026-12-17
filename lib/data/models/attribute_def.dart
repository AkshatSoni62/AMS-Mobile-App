import 'person_ref.dart';

/// One field definition. Lives inside category.attributes (default)
/// and assetType.customAttributes (custom).
class AttributeDef {
  const AttributeDef({
    required this.id,
    required this.label,
    required this.dataType,
    required this.required,
    this.options = const [],
    this.status = 'active',
    this.createdBy,
  });

  final String id;
  final String label;
  final String dataType; // text | alphanumeric | number | dateDuration | dropdown
  final bool required;
  final List<String> options;
  final String status; // active | inactive
  final PersonRef? createdBy;

  static const Map<String, String> dataTypes = {
    'text': 'Text',
    'alphanumeric': 'Alphanumeric',
    'number': 'Number',
    'dateDuration': 'Date / Duration',
    'dropdown': 'Dropdown',
  };

  String get dataTypeLabel => dataTypes[dataType] ?? dataType;

  bool get isActive => status == 'active';

  factory AttributeDef.fromMap(Map<String, dynamic> map) => AttributeDef(
        id: (map['id'] ?? '') as String,
        label: (map['label'] ?? '') as String,
        dataType: (map['dataType'] ?? 'text') as String,
        required: map['required'] == true,
        options: List<String>.from(map['options'] ?? const []),
        status: (map['status'] ?? 'active') as String,
        createdBy: map['createdBy'] is Map
            ? PersonRef.fromMap(Map<String, dynamic>.from(map['createdBy'] as Map))
            : null,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'dataType': dataType,
        'required': required,
        'options': options,
        'status': status,
        if (createdBy != null) 'createdBy': createdBy!.toMap(),
      };
}
