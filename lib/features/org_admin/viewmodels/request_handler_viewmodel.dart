import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../../../data/models/asset_request.dart';
import '../../../data/models/person_ref.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../employee/viewmodels/request_viewmodel.dart';
import 'asset_viewmodel.dart';

/// Live list of all requests of ONE organization (staff only).
/// Use it like:  ref.watch(orgRequestsProvider(orgId))
final orgRequestsProvider =
    StreamProvider.family<List<AssetRequest>, String>((ref, orgId) {
  return ref.watch(requestRepositoryProvider).watchRequests(orgId);
});

/// What the Asset Manager / Org Admin does with requests.
/// state = true while saving.
final requestHandlerProvider =
    NotifierProvider<RequestHandler, bool>(RequestHandler.new);

class RequestHandler extends Notifier<bool> {
  @override
  bool build() => false;

  PersonRef _me() {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) throw StateError('Not signed in');
    return PersonRef(uid: s.uid, name: s.name, role: s.role);
  }

  Future<String?> approve({
    required String orgId,
    required AssetRequest request,
    required Asset asset,
  }) {
    return _run(
      () => ref
          .read(requestRepositoryProvider)
          .approve(orgId: orgId, request: request, asset: asset, by: _me()),
    );
  }

  /// Take the asset back and close the employee's return request.
  Future<String?> processReturn({
    required String orgId,
    required AssetRequest request,
    required Asset asset,
    required String nextStatus, // available | underMaintenance
    required String remark,
  }) {
    return _run(
      () => ref
          .read(assetRepositoryProvider)
          .returnAsset(
            orgId: orgId,
            asset: asset,
            by: _me(),
            nextStatus: nextStatus,
            remark: remark,
            requestId: request.id,
          ),
    );
  }

  Future<String?> reject({
    required String orgId,
    required String requestId,
    required String remark,
  }) {
    return _run(
      () => ref
          .read(requestRepositoryProvider)
          .reject(
            orgId: orgId,
            requestId: requestId,
            remark: remark,
            by: _me(),
          ),
    );
  }

  // Runs a save: shows "saving", turns errors into friendly text.
  Future<String?> _run(Future<void> Function() action) async {
    state = true;
    try {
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
}
