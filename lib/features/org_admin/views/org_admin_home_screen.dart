import 'package:flutter/material.dart';

import '../../../core/widgets/placeholder_home.dart';
import '../../../data/models/user_session.dart';

class OrgAdminHomeScreen extends StatelessWidget {
  const OrgAdminHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return PlaceholderHome(title: 'Organization Admin', session: session);
  }
}
