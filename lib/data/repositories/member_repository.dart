import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants.dart';
import '../models/invitation.dart';
import '../models/org_member.dart';
import '../models/person_ref.dart';

/// What happened when adding a user to an organization.
enum CreateMemberOutcome {
  /// New Firebase Auth account + users/{uid} + member created.
  createdNew,

  /// Existing account found; invitation saved (orgId not added yet).
  invitedExisting,

  /// User already belongs to this organization.
  alreadyMember,

  /// A pending invitation already exists for this user and organization.
  alreadyInvited,
}

class CreateMemberResponse {
  const CreateMemberResponse({
    required this.outcome,
    this.emailSent = false,
  });

  final CreateMemberOutcome outcome;
  final bool emailSent;
}

/// All Firestore work for the members of ONE organization
/// (used by the Org Admin "Users" tab).
class MemberRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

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

  /// Live list of pending invitations for ONE user (by their Firebase UID).
  Stream<List<Invitation>> watchPendingInvitations(String uid) {
    return _db
        .collection(Collections.invitations)
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs
        .map(Invitation.fromDoc)
        .where((invite) => invite.isPending)
        .toList());
  }


  /// Pending invitations sent by ONE organization.
  Stream<List<Invitation>> watchOrgInvitations(String orgId) {
    return _db
        .collection(Collections.invitations)
        .where('orgId', isEqualTo: orgId)
        .where('status', whereIn:['pending', 'rejected'] )
        .snapshots()
        .map((snap) => snap.docs.map(Invitation.fromDoc).toList());
  }

  /// Adds a user to the organization.
  ///
  /// First checks if `users` already has a document with this email:
  ///  - If already in this org -> returns [CreateMemberOutcome.alreadyMember]
  ///  - If already invited     -> returns [CreateMemberOutcome.alreadyInvited]
  ///  - If existing in another org -> creates a pending invitation ONLY
  ///    (no new Firebase Auth account, does NOT touch `organizationIds`).
  ///  - If new -> runs the existing flow (second app + users/{uid} + member + email).
  Future<CreateMemberResponse> createMember({
    required String orgId,
    required String orgName,
    required String role, // Roles.assetManager or Roles.employee
    required String name,
    required String email,
    required String phone,
    required String department,
    required String designation,
    required PersonRef createdBy,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // ---- Step 0: Check if this email already has a Firestore user account ----
    final existingSnap = await _db
        .collection(Collections.users)
        .where('email', isEqualTo: cleanEmail)
        .limit(1)
        .get();

    if (existingSnap.docs.isNotEmpty) {
      final userDoc = existingSnap.docs.first;
      final existingUid = userDoc.id;
      final data = userDoc.data();
      final orgIds = List<String>.from(data['organizationIds'] ?? const []);

      if (orgIds.contains(orgId)) {
        return const CreateMemberResponse(
          outcome: CreateMemberOutcome.alreadyMember,
        );
      }

      final inviteRef =
          _db.collection(Collections.invitations).doc('${orgId}_$existingUid');
      final inviteSnap = await inviteRef.get();
      if (inviteSnap.exists && inviteSnap.data()?['status'] == 'pending') {
        return const CreateMemberResponse(
          outcome: CreateMemberOutcome.alreadyInvited,
        );
      }

      // Create pending invitation only. Do NOT create an Auth account or
      // add orgId to users/{uid}.organizationIds until accepted.
      await inviteRef.set({
        'orgId': orgId,
        'orgName': orgName,
        'uid': existingUid,
        'email': cleanEmail,
        'name': (data['name'] ?? name) as String,
        'phone': (data['phone'] ?? phone) as String,
        'role': role,
        'department': department,
        'designation': designation,
        'status': 'pending',
        'createdBy': createdBy.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return const CreateMemberResponse(
        outcome: CreateMemberOutcome.invitedExisting,
      );
    }

    // ---- Step 1: login on the second app ----
    final app = await _secondaryApp();
    final tempAuth = FirebaseAuth.instanceFor(app: app);
    final tempDb = FirebaseFirestore.instanceFor(app: app);

    // Fails here if the email is already used in Auth (nothing else was saved).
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
    bool emailSent;
    try {
      await _auth.sendPasswordResetEmail(email: cleanEmail);
      emailSent = true;
    } catch (_) {
      emailSent = false; // user is saved; only the email failed
    }
    return CreateMemberResponse(
      outcome: CreateMemberOutcome.createdNew,
      emailSent: emailSent,
    );
  }

  /// Accepts a pending invitation for the currently signed-in user:
  ///  1. adds orgId to users/{uid}.organizationIds via FieldValue.arrayUnion
  ///  2. creates organizations/{orgId}/members/{uid} using the existing UID
  ///  3. marks the invitation as accepted
  Future<void> acceptInvitation(Invitation invite) async {
    final inviteRef =
        _db.collection(Collections.invitations).doc(invite.id);
    final orgRef = _org(invite.orgId);
    final userRef = _db.collection(Collections.users).doc(invite.uid);
    final memberRef = orgRef.collection(Collections.members).doc(invite.uid);
    final prefix = invite.role == Roles.assetManager ? 'MGR' : 'EMP';

    await _db.runTransaction((tx) async {
      final inviteSnap = await tx.get(inviteRef);
      if (!inviteSnap.exists || inviteSnap.data()?['status'] != 'pending') {
        throw StateError('Invitation is no longer pending.');
      }

      final orgSnap = await tx.get(orgRef);
      final n = (orgSnap.data()?['nextUserNumber'] ?? 1) as int;

      tx.update(orgRef, {'nextUserNumber': n + 1});

      tx.set(memberRef, {
        'role': invite.role,
        'name': invite.name,
        'email': invite.email,
        'phone': invite.phone,
        'employeeId': '$prefix-${n.toString().padLeft(4, '0')}',
        'department': invite.department,
        'designation': invite.designation,
        'status': 'active',
        'hasLoggedIn': true, // existing account already signed in
        if (invite.createdBy != null) 'createdBy': invite.createdBy!.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(userRef, {
        'organizationIds': FieldValue.arrayUnion([invite.orgId]),
      });

      tx.update(inviteRef, {
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Rejects a pending invitation so it disappears from the user's list.
  Future<void> rejectInvitation(Invitation invite) {
   // return _db.collection(Collections.invitations).doc(invite.id).delete();
    return _db.collection(Collections.invitations).doc(invite.id).update({
      'status': 'rejected',
     'rejectedAt': FieldValue.serverTimestamp(),
    });
  }



  /// Deactivates or reactivates a member (status = "inactive" / "active").
  /// An inactive member can't sign in. Nothing is deleted.
  Future<void> setStatus(String orgId, String memberId, String status) {
    return _org(orgId).collection(Collections.members).doc(memberId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes a user that was added by mistake and never signed in.
  /// One BATCH deletes both records (all or nothing):
  ///  1. organizations/{orgId}/members/{memberId}
  ///  2. users/{memberId}
  /// (The login itself stays in Firebase Auth: without Cloud Functions the
  /// app can't delete it. That email can't be used again.)
  Future<void> deleteMember(String orgId, String memberId) {
    final batch = _db.batch();
    batch.delete(_org(orgId).collection(Collections.members).doc(memberId));
    batch.delete(_db.collection(Collections.users).doc(memberId));
    return batch.commit();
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
