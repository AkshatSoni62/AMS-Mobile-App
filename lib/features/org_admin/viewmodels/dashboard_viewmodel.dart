import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/dashboard_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>(
      (ref) => DashboardRepository(),
);

/// Live list of statuses of one collection of MY organization.
/// Use it like:  ref.watch(statusesProvider('assets'))
final statusesProvider = StreamProvider.family<List<String>, String>((
    ref,
    collection,
    ) {
  final String? orgId = ref.watch(authViewModelProvider).session?.orgId;
  if (orgId == null) return Stream.value(<String>[]);
  return ref
      .watch(dashboardRepositoryProvider)
      .watchStatuses(orgId, collection);
});

/// Counts how many items have the given status.
int countStatus(List<String> statuses, String status) =>
    statuses.where((s) => s == status).length;