import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/allocation.dart';
import '../../../data/models/asset.dart';
import '../../../data/repositories/asset_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/asset_viewmodel.dart';

/// Live list of the assets assigned to the SIGNED-IN person.
/// Use it like:  ref.watch(myAssetsProvider(orgId))
final myAssetsProvider = StreamProvider.family<List<Asset>, String>((
  ref,
  orgId,
) {
  final String? uid = ref.watch(authViewModelProvider).session?.uid;
  if (uid == null) return Stream.value(<Asset>[]);

  AssetRepository repo = ref.watch(assetRepositoryProvider);
  return repo.watchMyAssets(orgId, uid);
});

/// Live list of the allocation rows (history) of the SIGNED-IN person.
final myAllocationsProvider = StreamProvider.family<List<Allocation>, String>((
  ref,
  orgId,
) {
  final String? uid = ref.watch(authViewModelProvider).session?.uid;
  if (uid == null) return Stream.value(<Allocation>[]);

  AssetRepository repo = ref.watch(assetRepositoryProvider);
  return repo.watchMyAllocations(orgId, uid);
});
