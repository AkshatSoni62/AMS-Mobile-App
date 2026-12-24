import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../../../data/models/invitation.dart';
import '../../../data/models/org_member.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/member_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';


final memberRepositoryProvider =
    Provider<MemberRepository>((ref) => MemberRepository());

/// Live list of all members of one organization (pass the orgId).
final orgMembersProvider =
    StreamProvider.family<List<OrgMember>, String>((ref, orgId) {
  return ref.watch(memberRepositoryProvider).watchMembers(orgId);
});

/// Live list of pending invitations for one user (pass the uid).
final pendingInvitationsProvider =
    StreamProvider.family<List<Invitation>, String>((ref, uid) {
  return ref.watch(memberRepositoryProvider).watchPendingInvitations(uid);
});

final orgInvitationsProvider =
StreamProvider.family<List<Invitation>, String>((ref, orgId) {
  return ref.watch(memberRepositoryProvider).watchOrgInvitations(orgId);
});

/// Result of "Add user".
class AddMemberResult {
  const AddMemberResult({
    this.error,
    this.emailSent = false,
    this.invitedExisting = false,
  });
  final String? error; // null = user was created or invited
  final bool emailSent;
  final bool invitedExisting;
}

/// State = "is saving".
final memberActionsProvider =
    NotifierProvider<MemberActions, bool>(MemberActions.new);

class MemberActions extends Notifier<bool> {
  @override
  bool build() => false;

  Future<AddMemberResult> add({
    required String role,
    required String name,
    required String email,
    required String phone,
    required String department,
    required String designation,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null || s.orgId == null) {
      return const AddMemberResult(error: 'You are not signed in.');
    }

    state = true;
    try {
      final response = await ref
          .read(memberRepositoryProvider)
          .createMember(
            orgId: s.orgId!,
            orgName: s.orgName ?? '',
            role: role,
            name: name.trim(),
            email: email,
            phone: phone.replaceAll(' ', ''),
            department: department.trim(),
            designation: designation.trim(),
            createdBy: PersonRef(uid: s.uid, name: s.name, role: s.role),
          )
          .timeout(const Duration(seconds: 30));

      switch (response.outcome) {
        case CreateMemberOutcome.createdNew:
          return AddMemberResult(emailSent: response.emailSent);
        case CreateMemberOutcome.invitedExisting:
          return const AddMemberResult(invitedExisting: true);
        case CreateMemberOutcome.alreadyMember:
          return const AddMemberResult(
            error: 'This user is already a member of this organization.',
          );
        case CreateMemberOutcome.alreadyInvited:
          return const AddMemberResult(
            error:
                'An invitation has already been sent to this user for this organization.',
          );
      }
    } on TimeoutException {
      debugPrint('ADD MEMBER: timeout');
      return const AddMemberResult(
          error: 'No internet connection. Please try again.');
    } on FirebaseAuthException catch (e, stack) {
      debugPrint('ADD MEMBER AUTH ERROR: ${e.code} | ${e.message}\n$stack');
      return AddMemberResult(error: _authMessage(e.code));
    } on FirebaseException catch (e, stack) {
      debugPrint('ADD MEMBER FIREBASE ERROR: ${e.plugin} | ${e.code} | ${e.message}\n$stack');
      return AddMemberResult(
          error: e.code == 'permission-denied'
              ? 'You do not have permission to do this.'
              : 'Could not save (${e.code}).');
    } catch (e, stack) {
      debugPrint('ADD MEMBER UNKNOWN ERROR: $e\n$stack');
      return const AddMemberResult(
          error: 'Something went wrong. Please try again.');
    } finally {
      state = false;
    }
  }

  /// Accept a pending invitation to join another organization.
  /// Returns an error message, or null when it worked.
  Future<String?> acceptInvitation(Invitation invite) {
    return _run(
      () => ref.read(memberRepositoryProvider).acceptInvitation(invite),
    );
  }

  /// Reject a pending invitation.
  /// Returns an error message, or null when it worked.
  Future<String?> rejectInvitation(Invitation invite) {
    return _run(
      () => ref.read(memberRepositoryProvider).rejectInvitation(invite),
    );
  }

  /// Deactivate / reactivate a member.
  /// Returns an error message, or null when it worked.
  Future<String?> setStatus({
    required String orgId,
    required String memberId,
    required String status, // active | inactive
  }) {
    return _run(
      () => ref.read(memberRepositoryProvider).setStatus(orgId, memberId, status),
    );
  }

  /// Delete a member that never signed in.
  /// Returns an error message, or null when it worked.
  Future<String?> delete({required String orgId, required String memberId}) {
    return _run(
      () => ref.read(memberRepositoryProvider).deleteMember(orgId, memberId),
    );
  }

  // Runs a save: shows "saving", turns errors into friendly text.
  Future<String?> _run(Future<void> Function() action) async {
    state = true;
    try {
      // Without internet a Firestore write waits forever, so we time out.
      await action().timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'You do not have permission to do this.'
          : 'Could not save (${e.code}).';
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }

  String _authMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'network-request-failed':
        return 'No internet connection. Please try again.';
      default:
        return 'Could not create the account ($code).';
    }
  }
}
