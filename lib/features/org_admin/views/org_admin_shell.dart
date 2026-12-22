import 'package:material_ui/material_ui.dart';

import '../../../core/constants.dart';
import '../../../data/models/user_session.dart';
import '../../profile/views/profile_screen.dart';
import 'issues_screen.dart';
import 'org_admin_categories_screen.dart';
import 'org_admin_dashboard.dart';
import 'org_assets_screen.dart';
import 'org_users_screen.dart';

/// Org Admin app frame: bottom navigation with five tabs.
///
/// There is also a hidden 6th page, "Requests & Issues". It has no button in
/// the bottom bar; the dashboard opens it. Because it lives inside this frame
/// (and is not pushed on top of it), the bottom bar never disappears.
class OrgAdminShell extends StatefulWidget {
  const OrgAdminShell({super.key, required this.session});

  final UserSession session;

  @override
  State<OrgAdminShell> createState() => _OrgAdminShellState();
}

class _OrgAdminShellState extends State<OrgAdminShell> {
  // Which page is open: 0 Dashboard, 1 Users, 2 Assets, 3 Categories,
  // 4 Profile, 5 Requests & Issues (hidden page).
  int _index = 0;
  static const int _issuesPage = 5;

  static const _titles = [
    'Dashboard',
    'Users',
    'Assets',
    'Categories',
    'Profile',
    'Requests & Issues',
  ];

  // What the dashboard card asked for. The page starts with these values.
  String _userRole = Roles.assetManager; // Managers or Employees list
  String _assetFilter = 'all'; // all | available | allocated | ...
  String _issuesPart = 'requests'; // requests | returns | issues

  // A new key makes Flutter build the page again from scratch, so it starts
  // with the new role / filter. (A page that is already built would ignore
  // them.) Only the page that was asked for gets a new key.
  Key _usersKey = UniqueKey();
  Key _assetsKey = UniqueKey();
  Key _issuesKey = UniqueKey();

  void _openUsers(String role) {
    setState(() {
      _userRole = role;
      _usersKey = UniqueKey();
      _index = 1;
    });
  }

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
      _index = _issuesPage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool onIssuesPage = _index == _issuesPage;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        // The hidden page gets a back arrow that returns to the dashboard.
        leading: onIssuesPage
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _index = 0),
              )
            : null,
      ),

      // IndexedStack keeps all pages alive, and shows only the selected one.
      body: IndexedStack(
        index: _index,
        children: [
          OrgAdminDashboardScreen(
            session: widget.session,
            onOpenTab: (i) => setState(() => _index = i), // e.g. 3 = Categories
            onOpenUsers: _openUsers,
            onOpenAssets: _openAssets,
            onOpenIssues: _openIssues,
          ),
          OrgUsersScreen(
            key: _usersKey,
            session: widget.session,
            initialRole: _userRole,
          ),
          OrgAssetsScreen(key: _assetsKey, initialFilter: _assetFilter),
          const OrgCategoriesScreen(),
          const ProfileScreen(),
          IssuesScreen(
            key: _issuesKey,
            session: widget.session,
            initialPart: _issuesPart,
          ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        // On the hidden issues page, the Dashboard button stays highlighted.
        selectedIndex: onIssuesPage ? 0 : _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Users'),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Assets'),
          NavigationDestination(
              icon: Icon(Icons.category_outlined),
              selectedIcon: Icon(Icons.category),
              label: 'Categories'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }
}
