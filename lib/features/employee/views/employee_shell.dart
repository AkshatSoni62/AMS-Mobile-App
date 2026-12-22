import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import '../../profile/views/profile_screen.dart';
import 'my_assets_screen.dart';
import 'report_issue_tab.dart';
import 'requests_screen.dart';

/// Employee app frame: bottom navigation with four tabs.
/// All four tabs are built.
class EmployeeShell extends StatefulWidget {
  const EmployeeShell({super.key, required this.session});

  final UserSession session;

  @override
  State<EmployeeShell> createState() => _EmployeeShellState();
}

class _EmployeeShellState extends State<EmployeeShell> {
  int _index = 0; // which tab is open (0 = My Assets)

  static const _titles = ['My Assets', 'Requests', 'Report Issue', 'Profile'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),

      // IndexedStack keeps all tabs alive, and shows only the selected one.
      body: IndexedStack(
        index: _index,
        children: [
          MyAssetsScreen(session: widget.session),
          const RequestsScreen(),
          ReportIssueTab(session: widget.session),
          const ProfileScreen(),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'My Assets'),
          NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Requests'),
          NavigationDestination(
              icon: Icon(Icons.report_problem_outlined),
              selectedIcon: Icon(Icons.report_problem),
              label: 'Report Issue'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }
}
