import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/issue.dart';
import '../viewmodels/issue_viewmodel.dart';
import 'report_issue_screen.dart';


/// Issues reported on assets. Two lists:
///  - Employee Issues: reported by employees
///  - Asset Manager Issues: reported by any Asset Manager (they hold assets
///    too). Every manager can handle them. Here I can also report my own.
class AssetIssuesTab extends ConsumerStatefulWidget {
  const AssetIssuesTab({
    super.key,
    required this.orgId,
    required this.myUid,
    this.canReport = true, // false for the Org Admin (he can not raise issues)
  });

  final String orgId;
  final String myUid;
  final bool canReport;

  @override
  ConsumerState<AssetIssuesTab> createState() => _AssetIssuesTabState();
}

class _AssetIssuesTabState extends ConsumerState<AssetIssuesTab> {
  String _list = 'employee'; // employee | managers

  MaterialColor _color(String status) {
    return status == 'resolved' ? Colors.green : Colors.orange;
  }

  // Bottom sheet: choose the new status of the issue.
  Future<void> _manage(Issue issue) async {
    final String? status = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Change status',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ListTile(
            title: const Text('Under review'),
            onTap: () => Navigator.pop(sheetContext, 'underReview'),
          ),
          ListTile(
            title: const Text('In progress'),
            onTap: () => Navigator.pop(sheetContext, 'inProgress'),
          ),
          ListTile(
            title: const Text('Resolved'),
            onTap: () => Navigator.pop(sheetContext, 'resolved'),
          ),
        ],
      ),
    );
    if (status == null) return;
    if (!mounted) return;

// Remark popup
    var remark = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remark'),
        content: TextField(
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write a remark'),
          onChanged: (value) => remark = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await ref
        .read(issueRepositoryProvider)
        .saveRemark(widget.orgId, issue.id, remark.trim());
    if (!mounted) return;
    final String? error = await ref
        .read(issueActionsProvider.notifier)
        .setStatus(orgId: widget.orgId, issueId: issue.id, status: status);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'Status updated.')));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orgIssuesProvider(widget.orgId));

    Widget list;
    if (async.hasError) {
      list = Center(child: Text('Could not load issues.\n${async.error}'));
    } else if (!async.hasValue) {
      list = const Center(child: CircularProgressIndicator());
    } else {
      // Sort the issues into the two lists.
      final List<Issue> shown = [];
      for (final i in async.asData!.value) {
        final String? role = i.createdBy?.role;
        if (_list == 'managers' && role == 'assetManager') shown.add(i);
        if (_list == 'employee' && role == 'employee') shown.add(i);
      }
      list = shown.isEmpty
          ? const Center(child: Text('No issues here.'))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: shown.length,
              itemBuilder: (context, index) => _issueCard(shown[index]),
            );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'employee', label: Text('Employee Issues')),
              ButtonSegment(
                value: 'managers',
                label: Text('Asset Manager Issues'),
              ),
            ],
            selected: {_list},
            onSelectionChanged: (s) => setState(() => _list = s.first),
          ),
        ),
        // Managers can report a problem on their own asset.
        // The Org Admin only manages issues, so he does not get this button.
        if (_list == 'managers' && widget.canReport)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Report issue on my asset'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ReportIssueScreen(orgId: widget.orgId),
                  ),
                );
              },
            ),
          ),
        Expanded(child: list),
      ],
    );
  }

  Widget _issueCard(Issue i) {
    final bool saving = ref.watch(issueActionsProvider);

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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i.assetName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${i.assetCode} · ${i.categoryLabel}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                LabelPill(text: i.statusLabel, color: _color(i.status)),
              ],
            ),
            const Divider(height: 24),
            _info('Submitted by', i.createdBy?.name ?? '-'),
            _info('Managed by', i.handledBy?.name ?? 'Not assigned'),
            _info('Submitted at', dateText(i.createdAt)),
            if (i.description.isNotEmpty) _info('Problem', i.description),
            if (i.imageUrl != null && i.imageUrl!.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(i.imageUrl!, fit: BoxFit.cover),
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Text('ISSUE TRACKING'),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  TrackingStep(
                    title: i.statusLabel,
                    subtitle: 'Managed by ${i.handledBy?.name ?? '-'}',
                    current: true,
                  ),
                  TrackingStep(
                    title: 'Issue Reported',
                    subtitle:
                        '${dateText(i.createdAt)} · By ${i.createdBy?.name ?? '-'}',
                  ),
                ],
              ),
            ),
            if (i.status != 'resolved') ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: saving ? null : () => _manage(i),
                child: Text(
                  _list == 'managers'
                      ? 'Manage Manager Issue'
                      : 'Manage Employee Issue',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
