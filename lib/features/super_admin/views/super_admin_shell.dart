import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import '../../profile/views/profile_screen.dart';
import 'categories_screen.dart';
import 'organizations_screen.dart';
import 'super_admin_dashboard.dart';

/// Super Admin app frame: bottom navigation with four tabs.
class SuperAdminShell extends StatefulWidget {
  const SuperAdminShell({super.key, required this.session});

  final UserSession session;

  @override
  State<SuperAdminShell> createState() => _SuperAdminShellState();
}

class _SuperAdminShellState extends State<SuperAdminShell> {
  int _index = 0;
  String _orgFilter = 'all';

  static const _titles = ['Dashboard', 'Organizations', 'Categories', 'Profile'];

  void _openOrganizations(String filter) {
    setState(() {
      _orgFilter = filter;
      _index = 1;
    });
  }

  void _openCategories() {
    setState(() => _index = 2);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: IndexedStack(
        index: _index,
        children: [
          SuperAdminDashboardScreen(
            onOpenOrganizations: _openOrganizations,
            onOpenCategories: _openCategories,
          ),
          OrganizationsScreen(initialFilter: _orgFilter),
          const CategoriesScreen(),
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
              icon: Icon(Icons.business_outlined),
              selectedIcon: Icon(Icons.business),
              label: 'Organizations'),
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
