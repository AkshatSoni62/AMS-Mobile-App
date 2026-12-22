import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_request.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/my_asset_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import 'withdraw_request.dart';

/// "Return Request" part: my assets with a Return button, and below them
/// the status of my earlier return requests.
class ReturnAssetsList extends ConsumerWidget {
  const ReturnAssetsList({super.key});

  // Ask for a note, then send the return request.
  Future<void> _return(BuildContext context, WidgetRef ref, Asset asset) async {
    final controller = TextEditingController();
    final bool? send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Return ${asset.name}'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            hintText: 'e.g. Not needed any more',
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
            child: const Text('Send return request'),
          ),
        ],
      ),
    );
    if (send != true) return;

    final String? error = await ref
        .read(requestActionsProvider.notifier)
        .requestReturn(asset: asset, note: controller.text.trim());
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? 'Return request sent.')));
  }

  MaterialColor _color(String status) {
    if (status == 'returned') return Colors.green;
    if (status == 'rejected') return Colors.red;
    return Colors.orange;
  }

  String _label(String status) {
    if (status == 'returned') return 'Returned';
    if (status == 'rejected') return 'Rejected';
    return 'Pending';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? orgId = ref.watch(authViewModelProvider).session?.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    final assetsAsync = ref.watch(myAssetsProvider(orgId));
    final requests =
        ref.watch(myRequestsProvider(orgId)).asData?.value ?? <AssetRequest>[];
    final bool saving = ref.watch(requestActionsProvider);

    if (!assetsAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final assets = assetsAsync.asData!.value;

    // Only return requests, and the assets that already wait for a return.
    final returns = [
      for (final r in requests)
        if (r.type == 'return') r,
    ];
    final Set<String> waiting = {
      for (final r in returns)
        if (r.isPending) r.assetId,
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('MY ASSETS'),
        const SizedBox(height: 8),
        if (assets.isEmpty) const Text('You have no assets to return.'),
        for (final a in assets)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text(
                a.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(a.assetCode),
              trailing: waiting.contains(a.id)
                  ? const LabelPill(
                      text: 'Return requested',
                      color: Colors.orange,
                    )
                  : OutlinedButton(
                      onPressed: saving ? null : () => _return(context, ref, a),
                      child: const Text('Return'),
                    ),
            ),
          ),
        const SizedBox(height: 16),
        const Text('MY RETURN REQUESTS'),
        const SizedBox(height: 8),
        if (returns.isEmpty) const Text('No return requests yet.'),
        for (final r in returns)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                ListTile(
                  title: Text('${r.assetName} (${r.assetCode})'),
                  subtitle: Text(
                    'Requested: ${dateText(r.createdAt)}'
                    '${r.status == 'returned' ? '\nReturned to ${r.handledBy?.name ?? '-'}' : ''}',
                  ),
                  isThreeLine: r.status == 'returned',
                  trailing: LabelPill(
                    text: _label(r.status),
                    color: _color(r.status),
                  ),
                ),
                // A pending request can be withdrawn (then I can ask again).
                if (r.isPending)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => withdrawRequest(context, ref, r),
                      child: const Text('Withdraw request'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
