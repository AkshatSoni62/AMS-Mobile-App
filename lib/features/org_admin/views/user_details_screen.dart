import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/date_text.dart';
import '../../../core/widgets/asset_status_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/org_member.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/member_viewmodel.dart';

/// Details of one user (view only) with Deactivate / Delete buttons.
/// We receive only the member id and find the member in the live list,
/// so the screen updates by itself after a change.
class UserDetailsScreen extends ConsumerWidget {
  const UserDetailsScreen({
    super.key,
    required this.orgId,
    required this.memberId,
  });

  final String orgId;
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ---- 1. Find this member in the list ----
    final membersAsync = ref.watch(orgMembersProvider(orgId));
    final allMembers = membersAsync.asData?.value ?? <OrgMember>[];

    OrgMember? found;
    for (final m in allMembers) {
      if (m.id == memberId) found = m;
    }
    if (found == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('User details')),
        body: Center(
          child: membersAsync.hasValue
              ? const Text('This user was not found.')
              : const CircularProgressIndicator(),
        ),
      );
    }
    final OrgMember member = found; // from here on it is never null

    // ---- 2. The assets this user holds right now ----
    final allAssets =
        ref.watch(orgAssetsProvider(orgId)).asData?.value ?? <Asset>[];
    final List<Asset> heldAssets = [];
    for (final a in allAssets) {
      if (a.assignedTo?.uid == member.id) heldAssets.add(a);
    }

    final saving = ref.watch(memberActionsProvider);

    // Who is looking? An Org Admin can manage everyone here.
    // An Asset Manager can manage employees only.
    final String? myRole = ref.watch(authViewModelProvider).session?.role;
    final bool canManage =
        myRole == Roles.orgAdmin ||
        (myRole == Roles.assetManager && member.role == Roles.employee);

    // Delete is only for users who were invited and never signed in.
    final bool canDelete = !member.hasLoggedIn;

    return Scaffold(
      appBar: AppBar(title: Text(member.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---------- Name and status ----------
          Row(
            children: [
              Expanded(
                child: Text(
                  member.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Chip(label: Text(_statusText(member))),
            ],
          ),
          const SizedBox(height: 16),

          // ---------- Details ----------
          _card(context, 'Details', [
            _row('User ID', member.employeeId),
            _row('Role', _roleText(member.role)),
            _row('Email', member.email),
            _row('Phone', member.phone),
            _row('Department', member.department),
            _row('Designation', member.designation),
          ]),
          const SizedBox(height: 16),

          // ---------- Who added this user ----------
          _card(context, 'Added', [
            _row('Added by', member.createdBy?.name ?? '-'),
            _row('Added on', dateText(member.createdAt)),
            _row(
              'Sign in',
              member.hasLoggedIn
                  ? 'Signed in'
                  : 'Invited, has not signed in yet',
            ),
          ]),
          const SizedBox(height: 16),

          // ---------- Assets held ----------
          _card(context, 'Assets assigned (${heldAssets.length})', [
            if (heldAssets.isEmpty) const Text('No assets assigned.'),
            for (final a in heldAssets)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(a.name),
                subtitle: Text(a.assetCode),
                trailing: AssetStatusPill(status: a.status),
              ),
          ]),
          const SizedBox(height: 24),

          // ---------- Buttons (hidden when you may not manage this user) ----------
          if (canManage)
            OutlinedButton(
              onPressed: saving
                  ? null
                  : () => _changeStatus(context, ref, member),
              child: Text(
                member.isActive ? 'Deactivate user' : 'Reactivate user',
              ),
            ),
          if (canManage && canDelete) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              onPressed: saving
                  ? null
                  : () => _delete(context, ref, member, heldAssets.length),
              child: const Text('Delete user (added by mistake)'),
            ),
          ],
        ],
      ),
    );
  }

  // ===================== Actions =====================

  Future<void> _changeStatus(
    BuildContext context,
    WidgetRef ref,
    OrgMember member,
  ) async {
    final bool deactivating = member.isActive;

    final bool ok = await _confirm(
      context,
      title: deactivating ? 'Deactivate user?' : 'Reactivate user?',
      message: deactivating
          ? '${member.name} will not be able to sign in until you '
                'reactivate them. Nothing is deleted.'
          : '${member.name} will be able to sign in again.',
      button: deactivating ? 'Deactivate' : 'Reactivate',
    );
    if (!ok || !context.mounted) return;

    final String? error = await ref
        .read(memberActionsProvider.notifier)
        .setStatus(
          orgId: orgId,
          memberId: member.id,
          status: deactivating ? 'inactive' : 'active',
        );

    if (!context.mounted) return;
    _showMessage(context, error ?? 'User updated.');
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    OrgMember member,
    int assetCount,
  ) async {
    // A user who holds assets can't be deleted.
    if (assetCount > 0) {
      _showMessage(
        context,
        'This user holds $assetCount asset(s). Return or transfer them first.',
      );
      return;
    }

    final bool ok = await _confirm(
      context,
      title: 'Delete user?',
      message:
          '${member.name} (${member.email}) will be deleted for good. '
          'This email address can not be used to add a user again.',
      button: 'Delete',
    );
    if (!ok || !context.mounted) return;

    final String? error = await ref
        .read(memberActionsProvider.notifier)
        .delete(orgId: orgId, memberId: member.id);
    if (!context.mounted) return;

    if (error != null) {
      _showMessage(context, error);
      return;
    }

    // Take the messenger first: this screen closes with pop().
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(); // back to the list
    messenger.showSnackBar(const SnackBar(content: Text('User deleted.')));
  }

  // ===================== Small helpers =====================

  String _statusText(OrgMember m) {
    if (!m.isActive) return 'Inactive';
    if (!m.hasLoggedIn) return 'Invited';
    return 'Active';
  }

  String _roleText(String role) {
    switch (role) {
      case Roles.orgAdmin:
        return 'Org Admin';
      case Roles.assetManager:
        return 'Asset Manager';
      case Roles.employee:
        return 'Employee';
      default:
        return role;
    }
  }

  // "Are you sure?" popup. Gives true when the big button was pressed.
  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String button,
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(button),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // A card with a title and some rows.
  Widget _card(BuildContext context, String title, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  // One line: grey label on the left, value on the right ("-" if empty).
  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value.isEmpty ? '-' : value)),
        ],
      ),
    );
  }
}
