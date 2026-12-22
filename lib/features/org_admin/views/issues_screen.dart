import 'package:material_ui/material_ui.dart';

import '../../../core/constants.dart';
import '../../../data/models/user_session.dart';
import 'asset_issues_tab.dart';
import 'new_requests_tab.dart';
import 'returns_tab.dart';

/// "Requests & Issues" screen. The Asset Manager has it as a tab, the Org
/// Admin opens it from the dashboard. Three parts, switched at the top.
class IssuesScreen extends StatefulWidget {
  const IssuesScreen({
    super.key,
    required this.session,
    this.initialPart = 'requests', // requests | returns | issues
  });

  final UserSession session;
  final String initialPart;

  @override
  State<IssuesScreen> createState() => _IssuesScreenState();
}

class _IssuesScreenState extends State<IssuesScreen> {
  late String _part = widget.initialPart; // requests | returns | issues

  @override
  Widget build(BuildContext context) {
    final String? orgId = widget.session.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    Widget body;
    if (_part == 'requests') {
      body = NewRequestsTab(orgId: orgId);
    } else if (_part == 'returns') {
      body = ReturnsTab(orgId: orgId);
    } else {
      body = AssetIssuesTab(
        orgId: orgId,
        myUid: widget.session.uid,
        // The Org Admin manages issues but can not raise one.
        canReport: widget.session.role != Roles.orgAdmin,
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'requests', label: Text('New Requests')),
              ButtonSegment(value: 'returns', label: Text('Returns')),
              ButtonSegment(value: 'issues', label: Text('Asset Issues')),
            ],
            selected: {_part},
            onSelectionChanged: (s) => setState(() => _part = s.first),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
