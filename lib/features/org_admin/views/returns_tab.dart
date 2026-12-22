import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_request.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/request_handler_viewmodel.dart';
import 'return_asset_dialog.dart';

/// Return requests sent by employees.
/// "Process Return" takes the asset back from the employee.
class ReturnsTab extends ConsumerWidget {
  const ReturnsTab({super.key, required this.orgId});

  final String orgId;

  // Ask for the status after return + a remark, then take the asset back.
  Future<void> _process(
    BuildContext context,
    WidgetRef ref,
    AssetRequest request,
  ) async {
    final assets = ref.read(orgAssetsProvider(orgId)).asData?.value ?? <Asset>[];
    Asset? asset;
    for (final a in assets) {
      if (a.id == request.assetId) asset = a;
    }
    if (asset == null || asset.assignedTo?.uid != request.createdBy?.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This asset is not with this employee any more.')),
      );
      return;
    }

    final answer = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ReturnAssetDialog(holderName: request.createdBy?.name ?? ''),
    );
    if (answer == null) return;

    final String? error = await ref
        .read(requestHandlerProvider.notifier)
        .processReturn(
          orgId: orgId,
          request: request,
          asset: asset,
          nextStatus: answer['status']!,
          remark: answer['remark']!,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Asset returned.')),
    );
  }

  // Reject: the employee keeps the asset. An optional reason is saved.
  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    AssetRequest request,
  ) async {
    final controller = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject return request'),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Return request rejected.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saving = ref.watch(requestHandlerProvider);
    final async = ref.watch(orgRequestsProvider(orgId));

    if (async.hasError) {
      return Center(child: Text('Could not load returns.\n${async.error}'));
    }
    if (!async.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final returns = [
      for (final r in async.asData!.value)
        if (r.type == 'return') r,
    ];
    if (returns.isEmpty) {
      return const Center(child: Text('No return requests yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: returns.length,
      itemBuilder: (context, index) {
        final r = returns[index];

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
                        '${r.assetName} (${r.assetCode})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    LabelPill(
                      text: r.isPending
                          ? 'Pending'
                          : (r.status == 'rejected' ? 'Rejected' : 'Returned'),
                      color: r.isPending
                          ? Colors.orange
                          : (r.status == 'rejected'
                                ? Colors.red
                                : Colors.green),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Returned by: ${r.createdBy?.name ?? '-'} · '
                  '${dateText(r.createdAt)}',
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                const Text('RETURN TRACKING'),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      TrackingStep(
                        title: r.isPending
                            ? 'Awaiting Inspection'
                            : (r.status == 'rejected' ? 'Rejected' : 'Returned'),
                        subtitle: 'Managed by: ${r.handledBy?.name ?? '-'}',
                        current: true,
                      ),
                      TrackingStep(
                        title: 'Return Requested',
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
                              : () => _process(context, ref, r),
                          child: const Text('Process Return'),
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
