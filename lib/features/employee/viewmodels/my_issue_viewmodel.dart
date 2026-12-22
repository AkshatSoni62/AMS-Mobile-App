import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/issue.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/issue_viewmodel.dart';

/// Live list of the issues reported by the SIGNED-IN person.
/// Use it like:  ref.watch(myIssuesProvider(orgId))
final myIssuesProvider = StreamProvider.family<List<Issue>, String>((
  ref,
  orgId,
) {
  final String? uid = ref.watch(authViewModelProvider).session?.uid;
  if (uid == null) return Stream.value(<Issue>[]);

  return ref.watch(issueRepositoryProvider).watchMyIssues(orgId, uid);
});
