/// What the Profile screen shows about the logged-in user.
class ProfileData {
  const ProfileData({
    required this.name,
    required this.email,
    required this.phone,
    this.employeeId,
  });

  final String name;
  final String email;
  final String phone;
  final String? employeeId; // e.g. EMP-0001. Super Admin has none.
}
