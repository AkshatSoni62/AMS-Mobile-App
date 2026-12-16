import 'package:flutter/material.dart';

import '../../../core/widgets/placeholder_home.dart';
import '../../../data/models/user_session.dart';

class SuperAdminHomeScreen extends StatelessWidget {
  const SuperAdminHomeScreen({super.key, required this.session});

  final UserSession session;

  @override
  Widget build(BuildContext context) {
    return PlaceholderHome(title: 'Super Admin', session: session);
  }
}
