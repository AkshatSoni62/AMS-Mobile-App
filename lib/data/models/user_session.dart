/// Minimal id + name pair for an organization the user belongs to.
class OrgSummary {
  const OrgSummary({required this.id, required this.name});

  final String id;
  final String name;
}

/// Who is logged in right now: their profile plus role in their organization.
class UserSession {
  const UserSession({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.orgId,
    this.orgName,
    this.organizations = const [],
    this.phone = '',
    this.createdAt,
  });

  final String uid;
  final String name;
  final String email;
  final String role; // superAdmin | orgAdmin | assetManager | employee
  final String? orgId; // null for Super Admin
  final String? orgName;
  final List<OrgSummary> organizations; // all orgs this user belongs to
  final String phone; // empty when not added yet
  final DateTime? createdAt; // when the account was created
}

