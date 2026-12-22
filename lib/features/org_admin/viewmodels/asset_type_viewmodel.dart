import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/asset_type_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final assetTypeRepositoryProvider = Provider<AssetTypeRepository>(
      (ref) => AssetTypeRepository(),
);

/// Live list of all asset types of ONE organization.
/// Use it like:  ref.watch(orgAssetTypesProvider(orgId))
final orgAssetTypesProvider = StreamProvider.family<List<AssetType>, String>((
    ref,
    orgId,
    ) {
  return ref.watch(assetTypeRepositoryProvider).watchTypes(orgId);
});

/// Add type / save attributes / activate or deactivate.
/// State = "is saving". Each method returns an error message, or null if OK.
final assetTypeActionsProvider = NotifierProvider<AssetTypeActions, bool>(
  AssetTypeActions.new,
);

class AssetTypeActions extends Notifier<bool> {
  @override
  bool build() => false;

  AssetTypeRepository get _repo => ref.read(assetTypeRepositoryProvider);

  // Who is doing this? (saved as "createdBy")
  PersonRef _me() {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) throw StateError('Not signed in');
    return PersonRef(uid: s.uid, name: s.name, role: s.role);
  }

  // Gives a fresh type id, so a screen can know the id before saving.
  String newTypeId(String orgId) => _repo.newTypeId(orgId);

  Future<String?> addType({
    required String orgId,
    String? typeId, // optional: pass one from newTypeId()
    required String categoryId,
    required String name,
  }) {
    return _run(() => _repo.createType(
      orgId: orgId,
      typeId: typeId,
      categoryId: categoryId,
      name: name,
      createdBy: _me(),
    ));
  }

  Future<String?> saveAttributes({
    required String orgId,
    required String typeId,
    required List<AttributeDef> attributes,
  }) {
    return _run(() => _repo.saveAttributes(orgId, typeId, attributes));
  }

  Future<String?> setStatus({
    required String orgId,
    required String typeId,
    required String status,
  }) {
    return _run(() => _repo.setStatus(orgId, typeId, status));
  }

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
}