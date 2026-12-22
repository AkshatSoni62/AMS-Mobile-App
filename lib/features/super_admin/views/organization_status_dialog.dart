import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/organization.dart';
import '../viewmodels/organization_viewmodel.dart';

/// Asks "Are you sure?" and then deactivates (or reactivates) an organization.
Future<void> confirmOrganizationStatusChange(
  BuildContext context,
  WidgetRef ref,
  Organization org,
) async {
  final bool isDeactivating = org.isActive;

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
          isDeactivating ? 'Deactivate organization?' : 'Reactivate organization?'),
      content: Text(
        isDeactivating
            ? 'Nobody from "${org.name}" will be able to sign in until you '
                'reactivate it. Their data is not deleted.'
            : 'People from "${org.name}" will be able to sign in again.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(isDeactivating ? 'Deactivate' : 'Reactivate'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  final String? error = await ref
      .read(organizationActionsProvider.notifier)
      .setStatus(org.id, isDeactivating ? 'inactive' : 'active');

  if (error != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }
}
