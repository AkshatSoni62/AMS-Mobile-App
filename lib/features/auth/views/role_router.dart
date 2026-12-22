import 'package:material_ui/material_ui.dart';

import '../../../core/constants.dart';
import '../../../data/models/user_session.dart';
import '../../asset_manager/views/asset_manager_home_screen.dart';
import '../../employee/views/employee_home_screen.dart';
import '../../org_admin/views/org_admin_home_screen.dart';
import '../../super_admin/views/super_admin_home_screen.dart';

class RoleRouter extends StatelessWidget {
  const RoleRouter({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    switch (session.role) {
      case Roles.superAdmin:
        return SuperAdminHomeScreen(session: session);
      case Roles.orgAdmin:
        return OrgAdminHomeScreen(session: session);
      case Roles.assetManager:
        return AssetManagerHomeScreen(session: session);
      case Roles.employee:
        return EmployeeHomeScreen(session: session);
      default:
        return const Scaffold(body: Center(child: Text('Unknown role')));
    }
  }
}
