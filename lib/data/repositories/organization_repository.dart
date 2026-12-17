import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants.dart';
import '../models/organization.dart';
import '../models/person_ref.dart';

/// All Firestore work for organizations (Super Admin only).
/// Screens never call Firebase directly; they call this class
/// (through the ViewModel).
class OrganizationRepository {
  OrganizationRepository({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  // Shortcut to the "organizations" collection.
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(Collections.organizations);

  /// Live list of all organizations, sorted by name.
  Stream<List<Organization>> watchOrganizations() {
    return _col
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(Organization.fromDoc).toList());
  }

  /// Names of the Org Admin(s) of one organization.
  Future<List<String>> fetchAdminNames(String orgId) async {
    final snap = await _col
        .doc(orgId)
        .collection(Collections.members)
        .where('role', isEqualTo: Roles.orgAdmin)
        .get();
    return snap.docs.map((d) => (d.data()['name'] ?? '') as String).toList();
  }

  Future<void> update(
    String id, {
    required String name,
    required String contactEmail,
    required String contactNumber,
    required String address,
  }) {
    return _col.doc(id).update({
      'name': name,
      'contactEmail': contactEmail,
      'contactNumber': contactNumber,
      'address': address,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String id, String status) {
    return _col.doc(id).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------
  // Create organization + its first Org Admin (no Cloud Functions)
  // ---------------------------------------------------------------

  /// Returns true when the set-password email was sent.
  ///
  /// WHY A SECOND FIREBASE APP?
  ///  - Creating a login with createUserWithEmailAndPassword() also SIGNS IN
  ///    as that new person. On the normal app this would log the Super Admin
  ///    out and log in the new admin.
  ///  - Our security rules say users/{uid} can only be created by that
  ///    person's OWN account.
  ///  So we create the login and the users/{uid} document on a second,
  ///  temporary Firebase app ("adminCreator"). The Super Admin stays signed in
  ///  on the main app the whole time.
  ///
  /// Steps:
  ///  1. create the login                       (second app)
  ///  2. create users/{uid}                     (second app, as the new person)
  ///  3. create organization + member together  (main app, as Super Admin)
  ///  4. send the set-password email
  Future<bool> createWithAdmin({
    required String name,
    required String contactEmail,
    required String contactNumber,
    required String address,
    required String adminName,
    required String adminEmail,
    required String adminPhone,
    required PersonRef createdBy,
  }) async {
    final email = adminEmail.trim().toLowerCase();
    final orgRef = _col.doc(); // makes a new id; nothing is saved yet
    final orgCode = await _nextOrgCode();

    // ---- Step 1: create the login on the second app ----
    final app = await _secondaryApp();
    final tempAuth = FirebaseAuth.instanceFor(app: app);
    final tempDb = FirebaseFirestore.instanceFor(app: app);

    // Fails right here if the email is already used (nothing else was saved).
    final cred = await tempAuth.createUserWithEmailAndPassword(
      email: email,
      password: _randomPassword(), // the admin sets the real one by email
    );
    final adminUid = cred.user!.uid;

    try {
      // ---- Step 2: users/{uid} document (written as the new person) ----
      await tempDb.collection(Collections.users).doc(adminUid).set({
        'name': adminName,
        'email': email,
        'phone': adminPhone,
        'isSuperAdmin': false,
        'organizationIds': [orgRef.id],
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // ---- Step 3: organization + member in ONE batch ----
      // A batch saves everything or nothing.
      final batch = _db.batch();
      batch.set(orgRef, {
        'name': name,
        'orgCode': orgCode,
        'contactEmail': contactEmail,
        'contactNumber': contactNumber,
        'address': address,
        'details': '',
        'status': 'active',
        'nextAssetNumber': 1,
        'nextUserNumber': 2, // 1 is used by this first Org Admin
        'createdBy': createdBy.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      // The rules allow only these keys here (no updatedAt on create).
      batch.set(orgRef.collection(Collections.members).doc(adminUid), {
        'role': Roles.orgAdmin,
        'name': adminName,
        'email': email,
        'phone': adminPhone,
        'employeeId': 'ADM-0001',
        'status': 'active',
        'createdBy': createdBy.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (_) {
      // Step 2 or 3 failed. Delete the new login so the same email
      // can be used again. (If this also fails, we still show the real error.)
      try {
        await cred.user!.delete();
      } catch (_) {}
      rethrow;
    } finally {
      // Always sign the temporary account out.
      await tempAuth.signOut();
    }

    // ---- Step 4: set-password email ----
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return true;
    } catch (_) {
      return false; // organization is saved; only the email failed
    }
  }

  // Makes ORG-001, ORG-002 ... = number of organizations + 1
  Future<String> _nextOrgCode() async {
    final snap = await _col.count().get();
    final n = (snap.count ?? 0) + 1;
    return 'ORG-${n.toString().padLeft(3, '0')}';
  }

  // Gets the second Firebase app, creating it the first time.
  Future<FirebaseApp> _secondaryApp() async {
    try {
      return Firebase.app('adminCreator'); // already created before
    } catch (_) {
      return Firebase.initializeApp(
        name: 'adminCreator',
        options: Firebase.app().options,
      );
    }
  }

  // A random 24-character password. Nobody ever sees it;
  // the admin sets a real password using the email link.
  String _randomPassword() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random.secure();
    return List.generate(24, (_) => chars[rnd.nextInt(chars.length)]).join();
  }
}
