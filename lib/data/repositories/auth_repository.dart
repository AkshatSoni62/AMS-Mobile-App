import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/auth_failure.dart';
import '../../core/constants.dart';
import '../models/user_session.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  String _clean(String email) => email.trim().toLowerCase();

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: _clean(email),
      password: password,
    );
  }
  //Saves the Last preferred org
  Future<void> saveLastOrg(String uid, String orgId) {
    return _db.collection(Collections.users).doc(uid).update({'lastOrgId': orgId});
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: _clean(email));
  }

  Future<void> signOut() => _auth.signOut();

  /// Reads users/{uid}, then the membership, then the organization,
  /// and returns the session or throws an [AuthFailure].
  /// Pass [preferredOrgId] to switch to another organization the user belongs to.
  Future<UserSession> loadSession(String uid, {String? preferredOrgId}) async {
    final userSnap = await _db.collection(Collections.users).doc(uid).get();
    final user = userSnap.data();
    if (user == null) {
      throw const AuthFailure(
          'Your account setup is incomplete. Please contact your administrator.');
    }
    if (user['status'] != 'active') {
      throw const AuthFailure(
          'Your account has been deactivated. Please contact your administrator.');
    }

    final name = (user['name'] ?? '') as String;
    final email = (user['email'] ?? '') as String;
    final phone = (user['phone'] ?? '') as String;
    final createdAt = user['createdAt'] is Timestamp
        ? (user['createdAt'] as Timestamp).toDate()
        : null;

    if (user['isSuperAdmin'] == true) {
      return UserSession(
          uid: uid,
          name: name,
          email: email,
          role: Roles.superAdmin,
          phone: phone,
          createdAt: createdAt);
    }


    final orgIds = List<String>.from(user['organizationIds'] ?? const []);
    if (orgIds.isEmpty) {
      throw const AuthFailure('You are not a member of any organization yet.');
    }
    final wanted = preferredOrgId ?? user['lastOrgId'] as String?;
    final String orgId = orgIds.contains(wanted) ? wanted! : orgIds.first;

    final orgRef = _db.collection(Collections.organizations).doc(orgId);

    // Members are read before the organization, because the rules still allow
    // you to read your own membership when the organization is deactivated.
    final memberSnap =
    await orgRef.collection(Collections.members).doc(uid).get();
    final member = memberSnap.data();
    if (member == null) {
      throw const AuthFailure('You are not a member of this organization.');
    }
    if (member['status'] != 'active') {
      throw const AuthFailure(
          'Your account has been deactivated. Please contact your administrator.');
    }
    final role = member['role'] as String?;
    if (role == null || !Roles.all.contains(role) || role == Roles.superAdmin) {
      throw const AuthFailure('Your role is not valid. Please contact your administrator.');
    }

    DocumentSnapshot<Map<String, dynamic>> orgSnap;
    try {
      orgSnap = await orgRef.get();
    } on FirebaseException catch (e) {
      // The rules deny reading an inactive organization.
      if (e.code == 'permission-denied') {
        throw const AuthFailure(
            'Your organization has been deactivated. Please contact the platform administrator.');
      }
      rethrow;
    }
    final org = orgSnap.data();
    if (org == null || org['status'] != 'active') {
      throw const AuthFailure(
          'Your organization has been deactivated. Please contact the platform administrator.');
    }

    final activeOrgName = (org['name'] ?? orgId) as String;
    final List<OrgSummary> organizations = [];
    if (orgIds.length == 1) {
      organizations.add(OrgSummary(id: orgId, name: activeOrgName));
    } else {
      for (final id in orgIds) {
        if (id == orgId) {
          organizations.add(OrgSummary(id: id, name: activeOrgName));
          continue;
        }
        try {
          final snap =
              await _db.collection(Collections.organizations).doc(id).get();
          final orgName = (snap.data()?['name'] ?? id) as String;
          organizations.add(OrgSummary(id: id, name: orgName));
        } catch (_) {
          // Skip orgs that cannot be read (e.g. deactivated).
        }
      }
    }

    return UserSession(
      uid: uid,
      name: (member['name'] ?? name) as String,
      email: email,
      role: role,
      orgId: orgId,
      orgName: activeOrgName,
      organizations: organizations,
      phone: phone,
      createdAt: createdAt,
    );
  }
}
