import 'package:flutter/material.dart';

import '../../../core/widgets/coming_soon.dart';
import '../../../data/models/user_session.dart';
import '../../profile/views/profile_screen.dart';
import '../../org_admin/views/org_admin_categories_screen.dart';
import 'org_assets_screen.dart';
import 'org_users_screen.dart';

/// Org Admin app frame: bottom navigation with five tabs.
/// Only Profile is built so far; the others are "coming soon" placeholders.
class OrgAdminShell extends StatefulWidget {
  const OrgAdminShell({super.key, required this.session});

  final UserSession session;

  @override
  State<OrgAdminShell> createState() => _OrgAdminShellState();
}

class _OrgAdminShellState extends State<OrgAdminShell> {
  int _index = 0; // which tab is open (0 = Dashboard)

  static const _titles = ['Dashboard', 'Users', 'Assets', 'Categories', 'Profile'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),

      // IndexedStack keeps all tabs alive, and shows only the selected one.
      body: IndexedStack(
        index: _index,
        children: [
          const ComingSoon(label: 'Dashboard'),
          OrgUsersScreen(session: widget.session),
          const OrgAssetsScreen(),
          const OrgCategoriesScreen(),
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
