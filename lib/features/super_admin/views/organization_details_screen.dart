import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/organization.dart';
import '../viewmodels/organization_viewmodel.dart';
import 'organization_form_screen.dart';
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
      error: (_, __) => 'Could not load',
      data: (names) => names.isEmpty ? '-' : names.join(', '),
    );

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
