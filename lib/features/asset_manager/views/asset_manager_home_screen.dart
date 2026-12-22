import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_session.dart';
import 'asset_manager_shell.dart';

/// The role router opens this screen for an Asset Manager.
/// It simply shows the bottom-navigation frame.
class AssetManagerHomeScreen extends StatelessWidget {
  const AssetManagerHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return AssetManagerShell(session: session);
  }
}
