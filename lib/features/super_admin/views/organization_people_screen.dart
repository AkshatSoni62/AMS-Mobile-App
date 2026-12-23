import 'package:ams_app/features/org_admin/views/user_details_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../org_admin/views/user_details_screen.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/org_member.dart';
import '../../org_admin/viewmodels/member_viewmodel.dart';

/// View-only list of the people of ONE organization with ONE role
/// (Employees or Asset Managers). The Super Admin can only look.
class OrganizationPeopleScreen extends ConsumerWidget {
  const OrganizationPeopleScreen({
    super.key,
    required this.orgId,
    required this.role,
    required this.title,
  });

  final String orgId;
  final String role; // employee | assetManager
  final String title; // screen title

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orgMembersProvider(orgId));

    Widget body;
    if (async.hasError) {
      body = Center(child: Text('Could not load.\n${async.error}'));
    } else if (!async.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      // Keep only the people with this role.
      final people = [
        for (final m in async.asData!.value)
          if (m.role == role) m,
      ];
      body = people.isEmpty
          ? Center(child: Text('No ${title.toLowerCase()} yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: people.length,
              itemBuilder: (context, index) => _card(context, people[index]),
            );
    }

    return Scaffold(appBar: AppBar(title: Text(title)), body: body);
  }

  Widget _card(BuildContext context, OrgMember m) {
    final String second = [
      m.employeeId,
      m.designation,
    ].where((t) => t.isNotEmpty).join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(
          m.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('$second\n${m.email}'),
        isThreeLine: true,
        trailing: StatusPill(active: m.isActive),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => UserDetailsScreen(orgId: orgId, memberId: m.id,),
          ),
        ),

      ),
    );
  }
}
