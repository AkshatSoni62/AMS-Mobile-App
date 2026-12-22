import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_request.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/request_handler_viewmodel.dart';

/// Asset requests sent by employees. Approve (gives the asset) or reject.
class NewRequestsTab extends ConsumerWidget {
  const NewRequestsTab({super.key, required this.orgId});

  final String orgId;

  MaterialColor _color(String status) {
    if (status == 'approved') return Colors.green;
    if (status == 'rejected') return Colors.red;
    return Colors.orange;
  }

  String _label(String status) {
    if (status == 'approved') return 'Approved';
    if (status == 'rejected') return 'Rejected';
    return 'Pending';
  }

  void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Approve & Assign: give the asset to the employee.
  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    AssetRequest request,
  ) async {
    // Find the asset. It must still be available.
    final assets = ref.read(orgAssetsProvider(orgId)).asData?.value ?? <Asset>[];
    Asset? asset;
    for (final a in assets) {
      if (a.id == request.assetId) asset = a;
    }
    if (asset == null || asset.status != 'available') {
      _message(context, 'This asset is not available any more. Reject the request.');
      return;
    }

    final String? error = await ref
        .read(requestHandlerProvider.notifier)
        .approve(orgId: orgId, request: request, asset: asset);
    if (!context.mounted) return;
    _message(context, error ?? 'Approved. The asset is given to the employee.');
  }

  // Reject: ask for an optional reason first.
  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    AssetRequest request,
  ) async {
    final controller = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject request'),
        content: TextField(
          controller: controller,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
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
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final String? error = await ref
        .read(requestHandlerProvider.notifier)
        .reject(
          orgId: orgId,
          requestId: request.id,
          remark: controller.text.trim(),
        );
    if (!context.mounted) return;
    _message(context, error ?? 'Request rejected.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orgRequestsProvider(orgId));
    final bool saving = ref.watch(requestHandlerProvider);

    if (async.hasError) {
      return Center(child: Text('Could not load requests.\n${async.error}'));
    }
    if (!async.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    // Only "new asset" requests (returns have their own tab).
    final requests = [
      for (final r in async.asData!.value)
        if (r.type == 'new') r,
    ];
    if (requests.isEmpty) {
      return const Center(child: Text('No requests yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final r = requests[index];
        final String who =
            '${r.createdBy?.name ?? '-'}'
            '${r.createdBy?.code == null ? '' : ' (${r.createdBy!.code})'}';

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        who,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    LabelPill(text: _label(r.status), color: _color(r.status)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Requested: ${r.assetName} (${r.assetCode}) · '
                  '${dateText(r.createdAt)}',
                  style: const TextStyle(color: Colors.grey),
                ),
                if (r.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Reason: ${r.description}'),
                ],
                const SizedBox(height: 16),
                const Text('REQUEST TRACKING'),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      if (r.isPending)
                        const TrackingStep(
                          title: 'Awaiting Approval',
                          subtitle: 'Waiting for approval',
                          current: true,
                        )
                      else
                        TrackingStep(
                          title: _label(r.status),
                          subtitle: 'By ${r.handledBy?.name ?? '-'}',
                          current: true,
                        ),
                      TrackingStep(
                        title: 'Request Submitted',
                        subtitle:
                            '${dateText(r.createdAt)} · By ${r.createdBy?.name ?? '-'}',
                      ),
                    ],
                  ),
                ),
                if (r.isPending) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () => _approve(context, ref, r),
                          child: const Text('Approve & Assign'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => _reject(context, ref, r),
                          child: const Text('Reject'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
