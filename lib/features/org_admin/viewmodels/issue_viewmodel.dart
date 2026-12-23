import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../../../data/models/issue.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/issue_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final issueRepositoryProvider =
    Provider<IssueRepository>((ref) => IssueRepository());

/// Live list of all issues of ONE organization.
/// Use it like:  ref.watch(orgIssuesProvider(orgId))
final orgIssuesProvider =
    StreamProvider.family<List<Issue>, String>((ref, orgId) {
  return ref.watch(issueRepositoryProvider).watchIssues(orgId);
});

/// Actions on issues. state = true while saving.
final issueActionsProvider =
    NotifierProvider<IssueActions, bool>(IssueActions.new);

class IssueActions extends Notifier<bool> {
  @override
  bool build() => false;

  /// Report a problem on my own asset. Returns an error message, or null.
  Future<String?> report({
    required String orgId,
    required Asset asset,
    required String issueCategory,
    required String description,
    String? imageUrl,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) return 'Please sign in again.';
    final me = PersonRef(uid: s.uid, name: s.name, role: s.role);

    state = true;
    try {
      await ref
          .read(issueRepositoryProvider)
          .createIssue(
            orgId: orgId,
            asset: asset,
            issueCategory: issueCategory,
            description: description,
            imageUrl: imageUrl,
            by: me,
          )
          .timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'You cannot report an issue on this asset.'
          : 'Could not send (${e.code}).';
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }

  /// Returns an error message, or null when it worked.
  Future<String?> setStatus({
    required String orgId,
    required String issueId,
    required String status,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) return 'Please sign in again.';
    final me = PersonRef(uid: s.uid, name: s.name, role: s.role);

    state = true;
    try {
      await ref
          .read(issueRepositoryProvider)
          .setStatus(orgId: orgId, issueId: issueId, status: status, by: me)
          .timeout(const Duration(seconds: 10));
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
}
