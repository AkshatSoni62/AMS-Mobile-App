import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import 'org_admin_shell.dart';

/// The role router opens this screen for an Org Admin.
/// It simply shows the bottom-navigation frame.
class OrgAdminHomeScreen extends StatelessWidget {
  const OrgAdminHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return OrgAdminShell(session: session);
  }
}
