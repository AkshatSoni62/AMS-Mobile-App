import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_category.dart';
import '../viewmodels/category_viewmodel.dart';

/// Asks "Are you sure?" and then deactivates (or reactivates) a category.
/// Both the list screen and the details screen call this one function,
/// so the logic lives in only one place.
Future<void> confirmCategoryStatusChange(
  BuildContext context,
  WidgetRef ref,
  AssetCategory category,
) async {
  // If the category is active right now, we are about to deactivate it.
  final bool isDeactivating = category.isActive;

  // Show a popup and wait for the user to press a button.
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(
          isDeactivating ? 'Deactivate category?' : 'Reactivate category?',
        ),
        content: Text(
          isDeactivating
              ? '"${category.name}" will no longer be offered to organizations. '
                  'Existing assets are not affected.'
              : '"${category.name}" will be available to organizations again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false), // Cancel
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true), // Confirm
            child: Text(isDeactivating ? 'Deactivate' : 'Reactivate'),
          ),
        ],
      );
    },
  );

  // The user pressed Cancel (or tapped outside the popup).
  if (confirmed != true) return;

  // Save the new status in Firestore.
  // This returns an error message, or null when everything worked.
  final String? error = await ref
      .read(categoryActionsProvider.notifier)
      .setStatus(category.id, isDeactivating ? 'inactive' : 'active');

  // If something went wrong, show the message at the bottom of the screen.
  if (error != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error)),
    );
  }
}
