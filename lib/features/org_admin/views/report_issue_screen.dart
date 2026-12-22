import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset.dart';
import '../../../data/models/issue.dart';
import '../../employee/viewmodels/my_asset_viewmodel.dart';
import '../../employee/viewmodels/my_issue_viewmodel.dart';
import '../viewmodels/issue_viewmodel.dart';

/// Report a problem on one of MY assets (the assets assigned to me).
/// Works for any role. The employee screen can reuse it later.
class ReportIssueScreen extends ConsumerStatefulWidget {
  const ReportIssueScreen({super.key, required this.orgId});

  final String orgId;

  @override
  ConsumerState<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends ConsumerState<ReportIssueScreen> {
  final _description = TextEditingController();
  String? _assetId; // chosen asset
  String _category = 'hardware'; // chosen problem type
  String? _error;

  static const _categories = {
    'hardware': 'Hardware problem',
    'software': 'Software problem',
    'physicalDamage': 'Physical damage',
    'notWorking': 'Not working',
    'other': 'Other',
  };

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send(List<Asset> myAssets) async {
    Asset? asset;
    for (final a in myAssets) {
      if (a.id == _assetId) asset = a;
    }
    if (asset == null) {
      setState(() => _error = 'Please choose an asset.');
      return;
    }
    if (_description.text.trim().isEmpty) {
      setState(() => _error = 'Please describe the problem.');
      return;
    }

    final String? error = await ref
        .read(issueActionsProvider.notifier)
        .report(
          orgId: widget.orgId,
          asset: asset,
          issueCategory: _category,
          description: _description.text.trim(),
        );
    if (!mounted) return;

    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Issue reported.')));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myAssetsProvider(widget.orgId));
    final bool saving = ref.watch(issueActionsProvider);
    // Assets that already have an open issue are not listed again
    // (one open issue per asset avoids duplicates).
    final issues =
        ref.watch(myIssuesProvider(widget.orgId)).asData?.value ?? <Issue>[];
    final Set<String> hasOpenIssue = {
      for (final i in issues)
        if (i.status != 'resolved') i.assetId,
    };
    final myAssets = [
      for (final a in async.asData?.value ?? <Asset>[])
        if (!hasOpenIssue.contains(a.id)) a,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Report Issue')),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : myAssets.isEmpty
          ? const Center(
              child: Text(
                'No assets to report on.\nAssets with an open issue are not listed.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _assetId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Which asset?',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final a in myAssets)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text('${a.name} (${a.assetCode})'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _assetId = v),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'What is the problem?',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final e in _categories.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? 'other'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _description,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Describe the problem',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: saving ? null : () => _send(myAssets),
                  child: Text(saving ? 'Sending...' : 'Submit Issue'),
                ),
              ],
            ),
    );
  }
}
