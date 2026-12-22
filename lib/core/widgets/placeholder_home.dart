import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/user_session.dart';
import '../../features/auth/viewmodels/auth_viewmodel.dart';

/// Temporary home screen. Each role's real dashboard replaces this later.
class PlaceholderHome extends ConsumerWidget {
  const PlaceholderHome({super.key, required this.title, required this.session});

  final String title;
  final UserSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => ref.read(authViewModelProvider.notifier).logout(),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Welcome, ${session.name}',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(session.email),
              const SizedBox(height: 8),
              Text('Role: ${session.role}'),
              if (session.orgName != null) Text('Organization: ${session.orgName}'),
            ],
          ),
        ),
      ),
    );
  }
}
