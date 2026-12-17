import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/profile_data.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final profileRepositoryProvider =
    Provider<ProfileRepository>((ref) => ProfileRepository());

/// Live profile of the logged-in user.
final profileProvider = StreamProvider.autoDispose<ProfileData>((ref) {
  // We only need the session (who is logged in), not the whole login state.
  final session = ref.watch(authViewModelProvider.select((s) => s.session));
  if (session == null) return const Stream<ProfileData>.empty();

  return ref
      .watch(profileRepositoryProvider)
      .watchProfile(uid: session.uid, orgId: session.orgId);
});

/// Saves profile changes. State = "is saving".
final profileActionsProvider =
    NotifierProvider<ProfileActions, bool>(ProfileActions.new);

class ProfileActions extends Notifier<bool> {
  @override
  bool build() => false;

  /// Returns an error message, or null when saved.
  Future<String?> save({required String name, required String phone}) async {
    final session = ref.read(authViewModelProvider).session;
    if (session == null) return 'You are not signed in.';

    state = true;
    try {
      await ref
          .read(profileRepositoryProvider)
          .update(
            uid: session.uid,
            orgId: session.orgId,
            name: name.trim(),
            phone: phone.replaceAll(' ', ''),
          )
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
