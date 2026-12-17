import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../data/models/profile_data.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import 'edit_profile_screen.dart';

/// Profile tab. The same screen is used by all four roles.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  // Turns the stored role into a nice label.
  String _roleLabel(String role) {
    switch (role) {
      case Roles.superAdmin:
        return 'Super Admin';
      case Roles.orgAdmin:
        return 'Organization Admin';
      case Roles.assetManager:
        return 'Asset Manager';
      case Roles.employee:
        return 'Employee';
      default:
        return role;
    }
  }

  // Sends a "set a new password" link to the user's email.
  Future<void> _changePassword(
    BuildContext context,
    WidgetRef ref,
    String email,
  ) async {
    final String? error =
        await ref.read(authViewModelProvider.notifier).sendPasswordReset(email);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'A link to change your password was sent to $email.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authViewModelProvider).session;
    final profileAsync = ref.watch(profileProvider);

    if (session == null) {
      return const Center(child: Text('Not signed in.'));
    }

    return profileAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load your profile.\n$error',
              textAlign: TextAlign.center),
        ),
      ),
      data: (profile) => _buildProfile(context, ref, session.role,
          session.orgName, profile),
    );
  }

  Widget _buildProfile(
    BuildContext context,
    WidgetRef ref,
    String role,
    String? orgName,
    ProfileData profile,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final initial =
        profile.name.isEmpty ? '?' : profile.name.trim()[0].toUpperCase();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ---- Header: avatar, name, role ----
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(initial, style: const TextStyle(fontSize: 28)),
                ),
                const SizedBox(height: 12),
                Text(profile.name,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(_roleLabel(role)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // ---- Details ----
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _InfoRow(Icons.email_outlined, 'Email', profile.email),
                _InfoRow(Icons.phone_outlined, 'Phone',
                    profile.phone.isEmpty ? '-' : profile.phone),
                if (profile.employeeId != null)
                  _InfoRow(Icons.badge_outlined, 'ID', profile.employeeId!),
                if (orgName != null)
                  _InfoRow(Icons.business_outlined, 'Organization', orgName),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // ---- Buttons ----
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EditProfileScreen(profile: profile),
              ),
            );
          },
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit profile'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _changePassword(context, ref, profile.email),
          icon: const Icon(Icons.lock_reset),
          label: const Text('Change password'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => ref.read(authViewModelProvider.notifier).logout(),
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

/// One line: icon, small label, value.
class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final grey = Theme.of(context).colorScheme.outline;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: grey)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 15)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
