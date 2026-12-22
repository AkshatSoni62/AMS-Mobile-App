import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/allocation.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/asset_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final assetRepositoryProvider =
    Provider<AssetRepository>((ref) => AssetRepository());

/// Live list of all assets of ONE organization.
/// Use it like:  ref.watch(orgAssetsProvider(orgId))
final orgAssetsProvider =
    StreamProvider.family<List<Asset>, String>((ref, orgId) {
  return ref.watch(assetRepositoryProvider).watchAssets(orgId);
});

/// Live list of all allocations (asset history) of ONE organization.
/// Use it like:  ref.watch(orgAllocationsProvider(orgId))
final orgAllocationsProvider =
    StreamProvider.family<List<Allocation>, String>((ref, orgId) {
  return ref.watch(assetRepositoryProvider).watchAllocations(orgId);
});

/// Register an asset. State = "is saving".
/// Returns an error message, or null when it worked.
final assetActionsProvider =
    NotifierProvider<AssetActions, bool>(AssetActions.new);

class AssetActions extends Notifier<bool> {
  @override
  bool build() => false;

  Future<String?> register({
    required String orgId,
    required String name,
    required String categoryId,
    required String typeId,
    required Map<String, dynamic> values,
    required bool isGeneral,
    required String location,
    String? imageUrl,
    PersonRef? assignedTo,
  }) async {
    // Who is registering? Works for Org Admin and Asset Manager alike.
    final session = ref.read(authViewModelProvider).session;
    if (session == null) return 'You are not signed in.';

    state = true;
    try {
      await ref
          .read(assetRepositoryProvider)
          .registerAsset(
            orgId: orgId,
            name: name,
            categoryId: categoryId,
            typeId: typeId,
            values: values,
            isGeneral: isGeneral,
            location: location,
            imageUrl: imageUrl,
            createdBy: PersonRef(
              uid: session.uid,
              name: session.name,
              role: session.role,
            ),
            assignedTo: assignedTo,
          )
          .timeout(const Duration(seconds: 15));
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

  // Who is doing this? (saved in the history)
  PersonRef _me() {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) throw StateError('Not signed in');
    return PersonRef(uid: s.uid, name: s.name, role: s.role);
  }

  Future<String?> assign({
    required String orgId,
    required Asset asset,
    required PersonRef to,
  }) {
    return _run(
      () => ref
          .read(assetRepositoryProvider)
          .assign(orgId: orgId, asset: asset, to: to, by: _me()),
    );
  }

  Future<String?> transfer({
    required String orgId,
    required Asset asset,
    required PersonRef to,
  }) {
    return _run(
      () => ref
          .read(assetRepositoryProvider)
          .transfer(orgId: orgId, asset: asset, to: to, by: _me()),
    );
  }

  Future<String?> returnAsset({
    required String orgId,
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
          ),
    );
  }

  // Runs a save: shows "saving", turns errors into friendly text.
  // Returns an error message, or null when it worked.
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

  Future<String?> setStatus({
    required String orgId,
    required String assetId,
    required String status, // available | underMaintenance | retired
  }) {
    return _run(
      () => ref.read(assetRepositoryProvider).setStatus(orgId, assetId, status),
    );
  }

  Future<String?> delete({required String orgId, required String assetId}) {
    return _run(
      () => ref.read(assetRepositoryProvider).deleteAsset(orgId, assetId),
    );
  }

  /// Saves the edited details of an asset.
  /// Returns an error message, or null when it worked.
  Future<String?> updateDetails({
    required String orgId,
    required String assetId,
    required String name,
    required String categoryId,
    required String typeId,
    required String location,
    required Map<String, dynamic> values,
    required bool isGeneral,
    String? imageUrl,
  }) async {
    state = true;
    try {
      await ref
          .read(assetRepositoryProvider)
          .updateDetails(
            orgId: orgId,
            assetId: assetId,
            name: name,
            categoryId: categoryId,
            typeId: typeId,
            location: location,
            values: values,
            isGeneral: isGeneral,
            imageUrl: imageUrl,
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
