import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_request.dart';
import '../viewmodels/request_viewmodel.dart';

/// Asks "withdraw this request?", then deletes it.
/// Used for new-asset requests and return requests (pending ones only).
Future<void> withdrawRequest(
  BuildContext context,
  WidgetRef ref,
  AssetRequest request,
) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Withdraw request?'),
      content: Text(
        'Your ${request.type == 'return' ? 'return' : 'asset'} request for '
        '"${request.assetName}" will be removed. You can ask again later.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Withdraw'),
        ),
      ],
    ),
  );
  if (ok != true) return;

  final String? error = await ref
      .read(requestActionsProvider.notifier)
      .withdraw(request.id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(error ?? 'Request withdrawn.')));
}
