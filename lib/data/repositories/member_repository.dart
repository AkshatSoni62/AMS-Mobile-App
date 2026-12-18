import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants.dart';
import '../models/org_member.dart';
import '../models/person_ref.dart';

/// All Firestore work for the members of ONE organization
/// (used by the Org Admin "Users" tab).
class MemberRepository {
  MemberRepository({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> _org(String orgId) =>
      _db.collection(Collections.organizations).doc(orgId);

  /// Live list of every member of the organization, sorted by name.
  /// The screen picks managers / employees from it.
  Stream<List<OrgMember>> watchMembers(String orgId) {
    return _org(orgId)
        .collection(Collections.members)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(OrgMember.fromDoc).toList();
      list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Adds a user to the organization. Returns true when the
  /// set-password email was sent.
  ///
  /// Same idea as "Add organization": the login is made on a second,
  /// temporary Firebase app so the Org Admin stays signed in.
  ///  1. create the login                (second app)
  ///  2. create users/{uid}              (second app, as the new person)
  ///  3. get the next employee id and create the member (main app, one transaction)
  ///  4. send the set-password email
  Future<bool> createMember({
    required String orgId,
    required String role, // Roles.assetManager or Roles.employee
    required String name,
    required String email,
    required String phone,
    required String department,
    required String designation,
    required PersonRef createdBy,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // ---- Step 1: login on the second app ----
    final app = await _secondaryApp();
    final tempAuth = FirebaseAuth.instanceFor(app: app);
    final tempDb = FirebaseFirestore.instanceFor(app: app);

    // Fails here if the email is already used (nothing else was saved).
    final cred = await tempAuth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: _randomPassword(),
    );
    final uid = cred.user!.uid;

    try {
      // ---- Step 2: users/{uid} ----
      await tempDb.collection(Collections.users).doc(uid).set({
        'name': name,
        'email': cleanEmail,
        'phone': phone,
        'isSuperAdmin': false,
        'organizationIds': [orgId],
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // ---- Step 3: employee id + member, in one transaction ----
      final orgRef = _org(orgId);
      final prefix = role == Roles.assetManager ? 'MGR' : 'EMP';
      await _db.runTransaction((tx) async {
        final orgSnap = await tx.get(orgRef);
        final n = (orgSnap.data()?['nextUserNumber'] ?? 1) as int;
        tx.update(orgRef, {'nextUserNumber': n + 1});
        tx.set(orgRef.collection(Collections.members).doc(uid), {
          'role': role,
          'name': name,
          'email': cleanEmail,
          'phone': phone,
          'employeeId': '$prefix-${n.toString().padLeft(4, '0')}',
          'department': department,
          'designation': designation,
          'status': 'active',
          'hasLoggedIn': false, // becomes true on the first sign-in
          'createdBy': createdBy.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (_) {
      // Remove the new login so the same email can be used again.
      try {
        await cred.user!.delete();
      } catch (_) {}
      rethrow;
    } finally {
      await tempAuth.signOut();
    }

    // ---- Step 4: set-password email ----
    try {
      await _auth.sendPasswordResetEmail(email: cleanEmail);
      return true;
    } catch (_) {
      return false; // user is saved; only the email failed
    }
  }

  Future<FirebaseApp> _secondaryApp() async {
    try {
      return Firebase.app('adminCreator');
    } catch (_) {
      return Firebase.initializeApp(
        name: 'adminCreator',
        options: Firebase.app().options,
      );
    }
  }

  // Nobody sees this; the user sets a real password using the email link.
  String _randomPassword() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random.secure();
    return List.generate(24, (_) => chars[rnd.nextInt(chars.length)]).join();
  }
}
