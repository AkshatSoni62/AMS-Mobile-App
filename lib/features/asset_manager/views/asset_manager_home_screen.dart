import 'package:flutter/material.dart';

import '../../../core/widgets/placeholder_home.dart';
import '../../../data/models/user_session.dart';

class AssetManagerHomeScreen extends StatelessWidget {
  const AssetManagerHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return PlaceholderHome(title: 'Asset Manager', session: session);
  }
}
