/// Who is logged in right now: their profile plus role in their organization.
class UserSession {
  const UserSession({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.orgId,
    this.orgName,
    this.phone = '',
    this.createdAt,
  });

  final String uid;
  final String name;
  final String email;
  final String role; // superAdmin | orgAdmin | assetManager | employee
  final String? orgId; // null for Super Admin
  final String? orgName;
  final String phone; // empty when not added yet
  final DateTime? createdAt; // when the account was created
}

