import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/user_session.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/issue_viewmodel.dart';
import '../viewmodels/member_viewmodel.dart';

/// Org Admin "Dashboard" tab. Three parts:
///  1. six count cards (tap a card to open its list)
///  2. an "Asset Issues" card with a "Review Issues" button
///  3. a "Quick Access" list
///
/// The numbers are live. They come from the same providers the Users,
/// Assets and Issues screens already use, so nothing new is read from
/// Firestore and no new repository is needed.
class OrgAdminDashboardScreen extends ConsumerWidget {
  const OrgAdminDashboardScreen({
    super.key,
    required this.session,
    required this.onOpenTab,
    required this.onOpenUsers,
    required this.onOpenAssets,
    required this.onOpenIssues,
  });

  final UserSession session;

  // The dashboard does not open screens itself. It tells the shell
  // (org_admin_shell.dart) what to open, so the bottom bar stays visible.

  /// Open a bottom tab (3 = Categories).
  final void Function(int index) onOpenTab;

  /// Open the Users tab. role = Roles.assetManager or Roles.employee.
  final void Function(String role) onOpenUsers;

  /// Open the Assets tab. filter = all | available | allocated.
  final void Function(String filter) onOpenAssets;

  /// Open the Requests & Issues page. part = requests | returns | issues.
  final void Function(String part) onOpenIssues;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? orgId = session.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    final assetsAsync = ref.watch(orgAssetsProvider(orgId));
    final membersAsync = ref.watch(orgMembersProvider(orgId));
    final issuesAsync = ref.watch(orgIssuesProvider(orgId));

    if (assetsAsync.hasError || membersAsync.hasError || issuesAsync.hasError) {
      return const Center(child: Text('Could not load the dashboard.'));
    }
    if (!assetsAsync.hasValue ||
        !membersAsync.hasValue ||
        !issuesAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final assets = assetsAsync.asData!.value;
    final members = membersAsync.asData!.value;
    final issues = issuesAsync.asData!.value;

    // The numbers on the cards.
    final int employees = members.where((m) => m.role == Roles.employee).length;
    final int managers =
        members.where((m) => m.role == Roles.assetManager).length;
    final int registered = assets.length;
    final int available = assets.where((a) => a.status == 'available').length;
    final int assigned = assets.where((a) => a.status == 'allocated').length;
    final int openIssues = issues.where((i) => i.status != 'resolved').length;

    // The same dashboard is used by the Org Admin and the Asset Manager.
    // Only the Org Admin gets "Quick Access" and the "Asset Managers" link.
    final bool isOrgAdmin = session.role == Roles.orgAdmin;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Organization name
        if ((session.orgName ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              session.orgName!.toUpperCase(),
              style: const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),

        // ---- 1. Six count cards (two per row) ----
        _cardRow(
          _StatCard(
            label: 'Employees',
            value: employees,
            onTap: () => onOpenUsers(Roles.employee),
          ),
          _StatCard(
            label: 'Registered Assets',
            value: registered,
            onTap: () => onOpenAssets('all'),
          ),
        ),
        const SizedBox(height: 12),
        _cardRow(
          _StatCard(
            label: 'Asset Managers',
            value: managers,
            // An Asset Manager can not open the managers list, so no tap.
            onTap: isOrgAdmin ? () => onOpenUsers(Roles.assetManager) : null,
          ),
          _StatCard(
            label: 'Available Assets',
            value: available,
            color: Colors.green,
            onTap: () => onOpenAssets('available'),
          ),
        ),
        const SizedBox(height: 12),
        _cardRow(
          _StatCard(
            label: 'Assigned Assets',
            value: assigned,
            color: Colors.indigo,
            onTap: () => onOpenAssets('allocated'),
          ),
          _StatCard(
            label: 'Open Issues',
            value: openIssues,
            color: Colors.orange,
            onTap: () => onOpenIssues('issues'),
          ),
        ),
        const SizedBox(height: 16),

        // ---- 2. Asset Issues card ----
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Asset Issues',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Review employee and Asset Manager reports.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    LabelPill(text: '$openIssues Open', color: Colors.orange),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => onOpenIssues('issues'),
                  child: const Text('Review Issues'),
                ),
              ],
            ),
          ),
        ),

        // ---- 3. Quick Access (Org Admin only) ----
        if (isOrgAdmin) ..._quickAccess(),
      ],
    );
  }

  // The "Quick Access" title and list.
  List<Widget> _quickAccess() {
    return [
      const SizedBox(height: 24),
      const Text(
        'QUICK ACCESS',
        style: TextStyle(
          color: Colors.grey,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 8),
      Card(
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            _QuickItem(
              title: 'Manage Assets',
              onTap: () => onOpenAssets('all'),
            ),
            const Divider(height: 1),
            _QuickItem(
              title: 'Manage Users',
              onTap: () => onOpenUsers(Roles.assetManager),
            ),
            const Divider(height: 1),
            _QuickItem(title: 'Manage Categories', onTap: () => onOpenTab(3)),
            const Divider(height: 1),
            _QuickItem(
              title: 'Requests & Issues',
              onTap: () => onOpenIssues('requests'),
            ),
          ],
        ),
      ),
    ];
  }

  // Two cards side by side, always the same height.
  Widget _cardRow(Widget left, Widget right) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// One count card: small grey label, big number. Tap to open the list.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.onTap,
    this.color, // colour of the number (null = normal text colour)
  });

  final String label;
  final int value;
  final VoidCallback? onTap; // null = the card is not clickable
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 6),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the Quick Access list: title and an arrow.
class _QuickItem extends StatelessWidget {
  const _QuickItem({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
