import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../data/models/org_member.dart';
import '../../../data/models/user_session.dart';
import '../viewmodels/member_viewmodel.dart';
import 'org_user_form_screen.dart';

/// Org Admin "Users" tab: Managers / Employees of the organization.
class OrgUsersScreen extends ConsumerStatefulWidget {
  const OrgUsersScreen({super.key, required this.session});

  final UserSession session;

  @override
  ConsumerState<OrgUsersScreen> createState() => _OrgUsersScreenState();
}

class _OrgUsersScreenState extends ConsumerState<OrgUsersScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _role = Roles.assetManager; // which tab is selected

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAdd() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrgUserFormScreen(initialRole: _role),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final orgId = widget.session.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }
    final membersAsync = ref.watch(orgMembersProvider(orgId));
    final label = _role == Roles.assetManager ? 'managers' : 'employees';

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                    value: Roles.assetManager, label: Text('Managers')),
                ButtonSegment(value: Roles.employee, label: Text('Employees')),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search $label...',
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _openAdd,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          Expanded(
            child: membersAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load users.\n$e',
                      textAlign: TextAlign.center),
                ),
              ),
              data: (all) {
                final q = _query.trim().toLowerCase();
                final list = all.where((m) {
                  if (m.role != _role) return false;
                  if (q.isEmpty) return true;
                  return m.name.toLowerCase().contains(q) ||
                      m.email.toLowerCase().contains(q) ||
                      m.employeeId.toLowerCase().contains(q);
                }).toList();

                if (list.isEmpty) {
                  return Center(child: Text('No $label found.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _UserCard(member: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.member});

  final OrgMember member;

  void _showDetails(BuildContext context) {
     (
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(member.name,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            _row('User ID', member.employeeId),
            _row('Email', member.email),
            _row('Phone', member.phone),
            _row('Department', member.department),
            _row('Designation', member.designation),
            _row('Status', _statusText(member)),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 100,
                child: Text(label,
                    style: const TextStyle(color: Colors.black54))),
            Expanded(child: Text(value.isEmpty ? '-' : value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(member.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                _StatusChip(member: member),
              ],
            ),
            const SizedBox(height: 4),
            Text('${member.employeeId} • ${member.email}',
                style: const TextStyle(color: Colors.black54)),
            if (member.department.isNotEmpty ||
                member.designation.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                [member.designation, member.department]
                    .where((s) => s.isNotEmpty)
                    .join(' • '),
                style: const TextStyle(color: Colors.black54),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _showDetails(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('View details'),
            ),
          ],
        ),
      ),
    );
  }
}

String _statusText(OrgMember m) {
  if (!m.isActive) return 'Inactive';
  if (!m.hasLoggedIn) return 'Invited (not signed in yet)';
  return 'Active';
}

/// Green "Active", amber "Invited" (never signed in), grey "Inactive".
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.member});

  final OrgMember member;

  @override
  Widget build(BuildContext context) {
    final MaterialColor color;
    final String text;
    if (!member.isActive) {
      color = Colors.grey;
      text = 'Inactive';
    } else if (!member.hasLoggedIn) {
      color = Colors.orange;
      text = 'Invited';
    } else {
      color = Colors.green;
      text = 'Active';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(color: color.shade700, fontSize: 12)),
    );
  }
}
