/// Small object used by createdBy, handledBy, assignedTo, returnedBy.
class PersonRef {
  const PersonRef({
    required this.uid,
    required this.name,
    required this.role,
    this.code,
  });

  final String uid;
  final String name;
  final String role;
  final String? code; // employeeId, e.g. EMP-0001

  factory PersonRef.fromMap(Map<String, dynamic> map) => PersonRef(
    uid: (map['uid'] ?? '') as String,
    name: (map['name'] ?? '') as String,
    role: (map['role'] ?? '') as String,
    code: map['code'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'role': role,
    'code': code,
  };
}
