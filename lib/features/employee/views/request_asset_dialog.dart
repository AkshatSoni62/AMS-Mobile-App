import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../viewmodels/request_viewmodel.dart';

/// Asks "why do you need it?", then sends the request.
/// Used by the asset card and by the asset details screen.
Future<void> requestAsset(
  BuildContext context,
  WidgetRef ref,
  Asset asset,
  String? typeName,
) async {
  final controller = TextEditingController();

  final bool? send = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Request ${asset.name}'),
      content: TextField(
        controller: controller,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Why do you need it?',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Send request'),
        ),
      ],
    ),
  );
  if (send != true) return;

  final String? error = await ref
      .read(requestActionsProvider.notifier)
      .requestAsset(
        asset: asset,
        typeName: typeName ?? '',
        reason: controller.text.trim(),
      );

  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(error ?? 'Request sent to your Asset Manager.')),
  );
}
