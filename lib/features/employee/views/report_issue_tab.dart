import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/asset_status_pill.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/issue.dart';
import '../../../data/models/user_session.dart';
import '../viewmodels/my_asset_viewmodel.dart';
import '../viewmodels/my_issue_viewmodel.dart';
import 'issue_report_form.dart';
import 'my_asset_details_screen.dart';

/// Employee "Report Issue" tab:
///  - Assigned Assets: choose an asset and report a problem
///  - Previous Issues: the issues I reported before
class ReportIssueTab extends ConsumerStatefulWidget {
  const ReportIssueTab({super.key, required this.session});

  final UserSession session;

  @override
  ConsumerState<ReportIssueTab> createState() => _ReportIssueTabState();
}

class _ReportIssueTabState extends ConsumerState<ReportIssueTab> {
  String _part = 'assets'; // assets | previous
  String? _openAssetId; // the asset whose form is open (null = none)

  @override
  Widget build(BuildContext context) {
    final String? orgId = widget.session.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'assets', label: Text('Assigned Assets')),
              ButtonSegment(value: 'previous', label: Text('Previous Issues')),
            ],
            selected: {_part},
            onSelectionChanged: (s) => setState(() => _part = s.first),
          ),
        ),
        Expanded(
          child: _part == 'assets' ? _assets(orgId) : _previous(orgId),
        ),
      ],
    );
  }

  // ---------- Assigned Assets ----------
  Widget _assets(String orgId) {
    final async = ref.watch(myAssetsProvider(orgId));
    if (!async.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    // An asset with an open issue moves to "Previous Issues" until the
    // issue is resolved. This avoids duplicate issues.
    final issues =
        ref.watch(myIssuesProvider(orgId)).asData?.value ?? <Issue>[];
    final Set<String> hasOpenIssue = {
      for (final i in issues)
        if (i.status != 'resolved') i.assetId,
    };
    final assets = [
      for (final a in async.asData!.value)
        if (!hasOpenIssue.contains(a.id)) a,
    ];
    if (assets.isEmpty) {
      return const Center(
        child: Text('No assets to report on.\nAssets with an open issue are under Previous Issues.'),
      );
    }

    final String orgName = widget.session.orgName ?? '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('CHOOSE THE ASSET YOU NEED HELP WITH'),
        const SizedBox(height: 8),
        for (final a in assets) _assetCard(orgId, orgName, a),
      ],
    );
  }

  Widget _assetCard(String orgId, String orgName, Asset a) {
    final bool open = _openAssetId == a.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Asset ID: ${a.assetCode}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      Text(orgName, style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
                AssetStatusPill(status: a.status),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MyAssetDetailsScreen(
                      orgId: orgId,
                      assetId: a.id,
                      orgName: orgName,
                    ),
                  ),
                );
              },
              child: const Text('View Details'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              // Tap again to close the form.
              onPressed: () => setState(() => _openAssetId = open ? null : a.id),
              child: const Text('Report Issue'),
            ),
            if (open)
              IssueReportForm(
                orgId: orgId,
                orgName: orgName,
                asset: a,
                onDone: () => setState(() => _openAssetId = null),
              ),
          ],
        ),
      ),
    );
  }

  // ---------- Previous Issues ----------
  Widget _previous(String orgId) {
    final async = ref.watch(myIssuesProvider(orgId));
    if (async.hasError) {
      return Center(child: Text('Could not load issues.\n${async.error}'));
    }
    if (!async.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final issues = async.asData!.value;
    if (issues.isEmpty) {
      return const Center(child: Text('You have not reported any issue yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: issues.length,
      itemBuilder: (context, index) => _issueCard(issues[index]),
    );
  }

  Widget _issueCard(Issue i) {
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
                    i.assetName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                LabelPill(
                  text: i.statusLabel,
                  color: i.status == 'resolved' ? Colors.green : Colors.orange,
                ),
              ],
            ),
            Text(
              '${i.assetCode} · ${i.categoryLabel}',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(i.description),
            if (i.imageUrl != null && i.imageUrl!.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(i.imageUrl!, fit: BoxFit.cover),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Reported ${dateText(i.createdAt)}'
              '${i.handledBy == null ? '' : ' · Handled by ${i.handledBy!.name}'}',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
