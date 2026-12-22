import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../../../data/models/asset_request.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/request_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final requestRepositoryProvider = Provider<RequestRepository>(
  (ref) => RequestRepository(),
);

/// Live list of MY requests (new + return), newest first.
/// Use it like:  ref.watch(myRequestsProvider(orgId))
final myRequestsProvider = StreamProvider.family<List<AssetRequest>, String>((
  ref,
  orgId,
) {
  final String? uid = ref.watch(authViewModelProvider).session?.uid;
  if (uid == null) return Stream.value(<AssetRequest>[]);
  return ref.watch(requestRepositoryProvider).watchMyRequests(orgId, uid);
});

/// Actions on requests. state = true while saving.
final requestActionsProvider = NotifierProvider<RequestActions, bool>(
  RequestActions.new,
);

class RequestActions extends Notifier<bool> {
  @override
  bool build() => false;

  /// Withdraw (delete) my own pending request. Returns an error or null.
  Future<String?> withdraw(String requestId) async {
    final String? orgId = ref.read(authViewModelProvider).session?.orgId;
    if (orgId == null) return 'Please sign in again.';

    state = true;
    try {
      await ref
          .read(requestRepositoryProvider)
          .deleteRequest(orgId, requestId)
          .timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'This request '
          ''
          'an not be withdrawn any more.'
          : 'Could not withdraw (${e.code}).';
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }

  /// Ask to give an asset back. Returns an error message, or null.
  Future<String?> requestReturn({
    required Asset asset,
    required String note,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null || s.orgId == null) return 'Please sign in again.';
    final me = PersonRef(uid: s.uid, name: s.name, role: s.role);

    state = true;
    try {
      await ref
          .read(requestRepositoryProvider)
          .createReturnRequest(
            orgId: s.orgId!,
            asset: asset,
            note: note,
            by: me,
          )
          .timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'You cannot return this asset.'
          : 'Could not send (${e.code}).';
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }

  /// Returns an error message, or null when it worked.
  Future<String?> requestAsset({
    required Asset asset,
    required String typeName,
    required String reason,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null || s.orgId == null) return 'Please sign in again.';

    final me = PersonRef(uid: s.uid, name: s.name, role: s.role);

    state = true;
    try {
      await ref
          .read(requestRepositoryProvider)
          .createNewAssetRequest(
            orgId: s.orgId!,
            asset: asset,
            typeName: typeName,
            reason: reason,
            by: me,
          )
          .timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'You cannot request this asset. It may not be available any more.'
          : 'Could not send (${e.code}).';
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }
}
