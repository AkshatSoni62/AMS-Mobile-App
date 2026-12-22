import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import 'employee_shell.dart';

/// The role router opens this screen for an Employee.
/// It simply shows the bottom-navigation frame.
class EmployeeHomeScreen extends StatelessWidget {
  const EmployeeHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return EmployeeShell(session: session);
  }
}
