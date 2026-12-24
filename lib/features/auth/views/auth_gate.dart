import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/first_login_tracker.dart';
import '../viewmodels/auth_viewmodel.dart';
import 'login_screen.dart';
import 'role_router.dart';

/// Decides what to show: splash, login, or the user's role home.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authViewModelProvider);

    if (auth.status == AuthStatus.initializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.status == AuthStatus.signedIn && auth.session != null) {
      return FirstLoginTracker(
        key: ValueKey('${auth.session!.uid}-${auth.session!.orgId}'),
        session: auth.session!,
        child: RoleRouter(session: auth.session!),
      );
    }
    return const LoginScreen();
  }
}
