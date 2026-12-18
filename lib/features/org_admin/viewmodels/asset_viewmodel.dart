import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
}
