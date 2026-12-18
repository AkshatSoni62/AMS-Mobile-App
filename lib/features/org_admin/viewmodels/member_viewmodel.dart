import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Result of "Add user".
class AddMemberResult {
  const AddMemberResult({this.error, this.emailSent = false});
  final String? error; // null = user was created
  final bool emailSent;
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
      final sent = await ref
          .read(memberRepositoryProvider)
          .createMember(
            orgId: s.orgId!,
            role: role,
            name: name.trim(),
            email: email,
            phone: phone.replaceAll(' ', ''),
            department: department.trim(),
            designation: designation.trim(),
            createdBy: PersonRef(uid: s.uid, name: s.name, role: s.role),
          )
          .timeout(const Duration(seconds: 30));
      return AddMemberResult(emailSent: sent);
    } on TimeoutException {
      return const AddMemberResult(
          error: 'No internet connection. Please try again.');
    } on FirebaseAuthException catch (e) {
      return AddMemberResult(error: _authMessage(e.code));
    } on FirebaseException catch (e) {
      return AddMemberResult(
          error: e.code == 'permission-denied'
              ? 'You do not have permission to do this.'
              : 'Could not save (${e.code}).');
    } catch (_) {
      return const AddMemberResult(
          error: 'Something went wrong. Please try again.');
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
