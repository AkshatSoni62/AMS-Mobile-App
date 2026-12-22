import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import 'super_admin_shell.dart';

class SuperAdminHomeScreen extends StatelessWidget {
  const SuperAdminHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return SuperAdminShell(session: session);
  }
}