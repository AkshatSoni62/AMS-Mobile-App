import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants.dart';
import '../models/profile_data.dart';

/// Reads and saves the logged-in user's own details. Works for every role.
class ProfileRepository {
  ProfileRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Live profile data.
  /// - name, email, phone come from users/{uid}
  /// - employeeId comes from organizations/{orgId}/members/{uid}
  ///   (only when the user belongs to an organization)
  Stream<ProfileData> watchProfile({required String uid, String? orgId}) {
    return _db
        .collection(Collections.users)
        .doc(uid)
        .snapshots()
        .asyncMap((userSnap) async {
      final data = userSnap.data() ?? <String, dynamic>{};

      String? employeeId;
      if (orgId != null) {
        final memberSnap = await _db
            .collection(Collections.organizations)
            .doc(orgId)
            .collection(Collections.members)
            .doc(uid)
            .get();
        employeeId = memberSnap.data()?['employeeId'] as String?;
      }

      return ProfileData(
        name: (data['name'] ?? '') as String,
        email: (data['email'] ?? '') as String,
        phone: (data['phone'] ?? '') as String,
        employeeId: employeeId,
      );
    });
  }

  /// Always updates users/{uid}. The rules allow only name, phone, photoUrl
  /// there, so we must NOT write updatedAt to this document.
  /// If the user belongs to an organization (orgId != null), it also updates
  /// name and phone in organizations/{orgId}/members/{uid}.
  /// Super Admin has no organization. One batch = both saved or none.
  Future<void> update({
    required String uid,
    String? orgId,
    required String name,
    required String phone,
  }) {
    final batch = _db.batch();

    batch.update(_db.collection(Collections.users).doc(uid), {
      'name': name,
      'phone': phone,
    });

    if (orgId != null) {
      batch.update(
        _db
            .collection(Collections.organizations)
            .doc(orgId)
            .collection(Collections.members)
            .doc(uid),
        {'name': name, 'phone': phone, 'updatedAt': FieldValue.serverTimestamp()},
      );
    }
    return batch.commit();
  }
}
