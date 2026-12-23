import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../data/models/invitation.dart';
import '../../../data/models/profile_data.dart';
import '../../../data/models/user_session.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/member_viewmodel.dart';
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
      data: (profile) => _buildProfile(context, ref, session, profile),
    );
  }

  Future<void> _switchOrg(
    BuildContext context,
    WidgetRef ref,
    String orgId,
  ) async {
    final error =
        await ref.read(authViewModelProvider.notifier).switchOrganization(orgId);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _acceptInvitation(
    BuildContext context,
    WidgetRef ref,
    Invitation invite,
  ) async {
    final error =
        await ref.read(memberActionsProvider.notifier).acceptInvitation(invite);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Joined ${invite.orgName}.'),
      ),
    );
    if (error == null) {
      await ref.read(authViewModelProvider.notifier).refreshSession();
    }
  }

  Future<void> _rejectInvitation(
    BuildContext context,
    WidgetRef ref,
    Invitation invite,
  ) async {
    final error =
        await ref.read(memberActionsProvider.notifier).rejectInvitation(invite);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Invitation rejected.'),
      ),
    );
  }

  Widget _buildProfile(
    BuildContext context,
    WidgetRef ref,
    UserSession session,
    ProfileData profile,
  ) {
    final uid = session.uid;
    final role = session.role;
    final orgName = session.orgName;
    final scheme = Theme.of(context).colorScheme;
    final initial =
        profile.name.isEmpty ? '?' : profile.name.trim()[0].toUpperCase();
    final invitesAsync = ref.watch(pendingInvitationsProvider(uid));
    final accepting = ref.watch(memberActionsProvider);
    final switching = ref.watch(authViewModelProvider).busy;
    //final allInvites =
       // ref.watch(orgInvitationsProvider(orgId)).asData?.value ?? [];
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
        if (session.organizations.length > 1) ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: session.orgId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Switch organization',
              prefixIcon: Icon(Icons.swap_horiz),
            ),
            items: [
              for (final org in session.organizations)
                DropdownMenuItem(value: org.id, child: Text(org.name)),
            ],
            onChanged: switching
                ? null
                : (orgId) {
                    if (orgId != null) _switchOrg(context, ref, orgId);
                  },
          ),
        ],
        invitesAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              'Could not load invitations: $e',
              style: TextStyle(color: scheme.error),
            ),
          ),
          data: (invites) {
            if (invites.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Text('Pending invitations',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final invite in invites)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.mail_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  invite.orgName.isEmpty
                                      ? 'Organization invite'
                                      : invite.orgName,
                                  style:
                                      Theme.of(context).textTheme.titleSmall,
                                ),
                                Text('Role: ${_roleLabel(invite.role)}'),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: accepting
                                ? null
                                : () => _rejectInvitation(context, ref, invite),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text('Reject'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: accepting
                                ? null
                                : () => _acceptInvitation(context, ref, invite),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text('Accept'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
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
