import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import '../../org_admin/views/issues_screen.dart';
import '../../org_admin/views/org_admin_dashboard.dart';
import '../../org_admin/views/org_assets_screen.dart';
import '../../org_admin/views/org_users_screen.dart';
import '../../profile/views/profile_screen.dart';

/// Asset Manager app frame: bottom navigation with five tabs.
/// Dashboard, Employees, Assets and Issues use the same screens as the
/// Org Admin. The dashboard cards open the other tabs of this frame, so the
/// bottom bar always stays visible.
class AssetManagerShell extends StatefulWidget {
  const AssetManagerShell({super.key, required this.session});

  final UserSession session;

  @override
  State<AssetManagerShell> createState() => _AssetManagerShellState();
}

class _AssetManagerShellState extends State<AssetManagerShell> {
  int _index = 0; // which tab is open (0 = Dashboard)

  static const _titles = [
    'Dashboard',
    'Employees',
    'Assets',
    'Issues',
    'Profile',
  ];

  // What the dashboard card asked for. The tab starts with these values.
  String _assetFilter = 'all'; // all | available | allocated | ...
  String _issuesPart = 'requests'; // requests | returns | issues

  // A new key makes Flutter build the tab again from scratch, so it starts
  // with the new filter. (A tab that is already built would ignore it.)
  Key _assetsKey = UniqueKey();
  Key _issuesKey = UniqueKey();

  void _openAssets(String filter) {
    setState(() {
      _assetFilter = filter;
      _assetsKey = UniqueKey();
      _index = 2;
    });
  }

  void _openIssues(String part) {
    setState(() {
      _issuesPart = part;
      _issuesKey = UniqueKey();
      _index = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),

      // IndexedStack keeps all tabs alive, and shows only the selected one.
      body: IndexedStack(
        index: _index,
        children: [
          OrgAdminDashboardScreen(
            session: widget.session,
            onOpenTab: (i) => setState(() => _index = i),
            // An Asset Manager only has the Employees list (no managers).
            onOpenUsers: (role) => setState(() => _index = 1),
            onOpenAssets: _openAssets,
            onOpenIssues: _openIssues,
          ),
          // employeesOnly: an Asset Manager manages employees only.
          OrgUsersScreen(session: widget.session, employeesOnly: true),
          OrgAssetsScreen(key: _assetsKey, initialFilter: _assetFilter),
          IssuesScreen(
            key: _issuesKey,
            session: widget.session,
            initialPart: _issuesPart,
          ),
          const ProfileScreen(),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Employees'),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Assets'),
          NavigationDestination(
              icon: Icon(Icons.report_problem_outlined),
              selectedIcon: Icon(Icons.report_problem),
              label: 'Issues'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }
}
