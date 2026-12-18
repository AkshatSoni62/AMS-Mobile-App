import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_category.dart';
import '../../../data/models/attribute_def.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/category_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final categoryRepositoryProvider =
    Provider<CategoryRepository>((ref) => CategoryRepository());

/// Live list of GLOBAL categories.
final categoriesProvider = StreamProvider<List<AssetCategory>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategories();
});

/// NEW: live list of ONE organization's own categories.
/// ".family" means we pass in a value (the orgId) when we use it:
///   ref.watch(orgCategoriesProvider('demo_org'))
final orgCategoriesProvider =
    StreamProvider.family<List<AssetCategory>, String>((ref, orgId) {
  return ref.watch(categoryRepositoryProvider).watchOrgCategories(orgId);
});

/// Live list of organization categories from ALL organizations (Super Admin).
final allOrgCategoriesProvider = StreamProvider<List<AssetCategory>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAllOrgCategories();
});




/// Add / edit / activate / deactivate. State = "is saving".
/// Every method returns an error message, or null on success.
final categoryActionsProvider =
    NotifierProvider<CategoryActions, bool>(CategoryActions.new);

class CategoryActions extends Notifier<bool> {
  @override
  bool build() => false;

  CategoryRepository get _repo => ref.read(categoryRepositoryProvider);

  // Who is doing this? (saved as "createdBy")
  PersonRef _me() {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) throw StateError('Not signed in');
    return PersonRef(uid: s.uid, name: s.name, role: s.role);
  }

  Future<String?> save({
    String? id, // null = create a new category, set = edit this one
    String? orgId, // NEW: null = global (Super Admin), set = organization category
    required String name,
    required String description,
    required List<AttributeDef> attributes,
    required List<SuggestedType> suggestedTypes,
  }) {
    return _run(() {
      if (id == null) {
        return _repo.create(
          orgId: orgId,
          name: name,
          description: description,
          attributes: attributes,
          suggestedTypes: suggestedTypes,
          createdBy: _me(),
        );
      }
      return _repo.update(
        id,
        name: name,
        description: description,
        attributes: attributes,
        suggestedTypes: suggestedTypes,
      );
    });
  }

  Future<String?> setStatus(String id, String status) {
    return _run(() => _repo.setStatus(id, status));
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
