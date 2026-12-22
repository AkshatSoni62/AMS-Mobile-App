import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/asset_viewmodel.dart';

/// How many assets are loaded each time.
const int availableAssetsPageSize = 20;

/// What the screen shows.
class AvailableAssetsState {
  const AvailableAssetsState({
    this.assets = const [],
    this.loading = false,
    this.hasMore = true,
    this.error,
  });

  final List<Asset> assets; // all pages loaded so far
  final bool loading; // true while a page is loading
  final bool hasMore; // false when everything is loaded
  final String? error; // error message, or null
}

/// Loads the available assets page by page (no stream, no live updates).
/// Pull to refresh or change the filter to load again.
final availableAssetsProvider =
    NotifierProvider<AvailableAssetsViewModel, AvailableAssetsState>(
      AvailableAssetsViewModel.new,
    );

class AvailableAssetsViewModel extends Notifier<AvailableAssetsState> {
  // Where the next page starts, and the type filter we are using.
  DocumentSnapshot<Map<String, dynamic>>? _lastDoc;
  String? _typeId;
  String? _categoryId;

  @override
  AvailableAssetsState build() => const AvailableAssetsState();

  /// Starts again from the first page. [typeId] null = all asset types.
  Future<void> loadFirstPage({String? typeId, String? categoryId}) async {
    _lastDoc = null;
    _typeId = typeId;
    _categoryId = categoryId;
    state = const AvailableAssetsState(loading: true);
    await _loadPage(<Asset>[]);
  }

  /// Loads the next page and adds it below the assets we already have.
  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    final old = state.assets;
    state = AvailableAssetsState(assets: old, loading: true);
    await _loadPage(old);
  }

  // Loads one page and puts [old] + the new assets in the state.
  Future<void> _loadPage(List<Asset> old) async {
    final String? orgId = ref.read(authViewModelProvider).session?.orgId;
    if (orgId == null) {
      state = AvailableAssetsState(
        assets: old,
        hasMore: false,
        error: 'No organization found.',
      );
      return;
    }

    try {
      final page = await ref
          .read(assetRepositoryProvider)
          .getAvailableAssetsPage(
            orgId,
            limit: availableAssetsPageSize,
            after: _lastDoc,
            typeId: _typeId,
            categoryId: _categoryId,
          )
          .timeout(const Duration(seconds: 15));

      _lastDoc = page.lastDoc;
      state = AvailableAssetsState(
        assets: [...old, ...page.assets],
        hasMore: page.hasMore,
      );
    } on TimeoutException {
      state = AvailableAssetsState(
        assets: old,
        error: 'No internet connection. Please try again.',
      );
    } on FirebaseException catch (e) {
      state = AvailableAssetsState(
        assets: old,
        error: e.code == 'permission-denied'
            ? 'You do not have permission to do this.'
            : 'Could not load assets (${e.code}).',
      );
    } catch (_) {
      state = AvailableAssetsState(
        assets: old,
        error: 'Something went wrong. Please try again.',
      );
    }
  }
}
