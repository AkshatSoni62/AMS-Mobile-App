import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/org_member.dart';
import '../../../data/models/organization.dart';
import '../../org_admin/viewmodels/asset_type_viewmodel.dart';
import '../../org_admin/viewmodels/asset_viewmodel.dart';
import '../../org_admin/viewmodels/member_viewmodel.dart';
import '../viewmodels/organization_viewmodel.dart';
import 'organization_assets_screen.dart';
import 'organization_form_screen.dart';
import 'organization_people_screen.dart';
import 'organization_status_dialog.dart';

/// Everything about ONE organization, with Edit and Deactivate buttons.
/// We only receive the id and look it up in the live list,
/// so this screen refreshes by itself after an edit.
class OrganizationDetailsScreen extends ConsumerWidget {
  const OrganizationDetailsScreen({super.key, required this.orgId});

  final String orgId;

  Organization? _find(List<Organization> list) {
    for (final o in list) {
      if (o.id == orgId) return o;
    }
    return null;
  }

  String _orDash(String v) => v.isEmpty ? '-' : v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list =
        ref.watch(organizationsProvider).asData?.value ?? <Organization>[];
    final org = _find(list);

    if (org == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final bool isSaving = ref.watch(organizationActionsProvider);
    final adminsAsync = ref.watch(organizationAdminsProvider(org.id));
    final adminText = adminsAsync.when(
      loading: () => 'Loading...',
      error: (_, _) => 'Could not load',
      data: (names) => names.isEmpty ? '-' : names.join(', '),
    );

    // ---- Numbers for the overview (counted from the live lists) ----
    final members =
        ref.watch(orgMembersProvider(org.id)).asData?.value ?? <OrgMember>[];
    final assets =
        ref.watch(orgAssetsProvider(org.id)).asData?.value ?? <Asset>[];
    final types =
        ref.watch(orgAssetTypesProvider(org.id)).asData?.value ??
        <AssetType>[];

    int employees = 0;
    int managers = 0;
    int orgAdmin = 0;
    for (final m in members) {
      if (m.role == Roles.employee) employees++;
      if(m.role == Roles.orgAdmin) orgAdmin++;
      if (m.role == Roles.assetManager) managers++;
    }
    int available = 0;
    int allocated = 0;
    int maintenance = 0;
    for (final a in assets) {
      if (a.status == 'available') available++;
      if (a.status == 'allocated') allocated++;
      if (a.status == 'underMaintenance') maintenance++;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Organization')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---- Name, ID, status ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(org.name,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text('Organization ID: ${org.orgCode}'),
                  const SizedBox(height: 12),
                  StatusPill(active: org.isActive),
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
                  _Row(Icons.email_outlined, 'Contact Email',
                      _orDash(org.contactEmail)),
                  _Row(Icons.phone_outlined, 'Contact Number',
                      _orDash(org.contactNumber)),
                  _Row(Icons.admin_panel_settings_outlined, 'Org Admin',
                      adminText),
                  _Row(Icons.location_on_outlined, 'Address',
                      _orDash(org.address)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ---- Overview ----
          Text('Overview', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Count('Total assets', assets.length),
              _Count('Available', available),
              _Count('Allocated', allocated),
              _Count('Maintenance', maintenance),
              _Count('Asset types', types.length),
            ],
          ),
          const SizedBox(height: 16),

          // ---- Employees, Asset Managers, Assets (view only) ----
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outlined),
                  title: const Text('Org Admin'),
                  trailing: Text('$orgAdmin'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => OrganizationPeopleScreen(
                        orgId: org.id,
                        role: Roles.orgAdmin,
                        title: 'Org Admin',
                      ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: const Text('Employees'),
                  trailing: Text('$employees'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => OrganizationPeopleScreen(
                        orgId: org.id,
                        role: Roles.employee,
                        title: 'Employees',
                      ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Asset Managers'),
                  trailing: Text('$managers'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => OrganizationPeopleScreen(
                        orgId: org.id,
                        role: Roles.assetManager,
                        title: 'Asset Managers',
                      ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('Assets'),
                  trailing: Text('${assets.length}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => OrganizationAssetsScreen(orgId: org.id),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ---- Buttons ----
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => OrganizationFormScreen(organization: org)),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Organization'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: isSaving
                ? null
                : () => confirmOrganizationStatusChange(context, ref, org),
            icon: Icon(org.isActive
                ? Icons.block_outlined
                : Icons.check_circle_outline),
            label: Text(org.isActive
                ? 'Deactivate Organization'
                : 'Reactivate Organization'),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value);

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
          Icon(icon, size: 22, color: AppTheme.primary),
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

/// A small card: a number and what it counts.
class _Count extends StatelessWidget {
  const _Count(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 110,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$value', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
