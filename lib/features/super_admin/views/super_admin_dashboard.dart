import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../viewmodels/category_viewmodel.dart';
import '../viewmodels/organization_viewmodel.dart';

/// Super Admin "Dashboard" tab. Matches the Org Admin dashboard style:
/// clickable count cards using the existing live providers.
class SuperAdminDashboardScreen extends ConsumerWidget {
  const SuperAdminDashboardScreen({
    super.key,
    required this.onOpenOrganizations,
    required this.onOpenCategories,
  });

  /// Open the Organizations tab. filter = all | active | inactive.
  final void Function(String filter) onOpenOrganizations;

  /// Open the Categories tab.
  final VoidCallback onOpenCategories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgsAsync = ref.watch(organizationsProvider);
    final globalCatsAsync = ref.watch(categoriesProvider);

    if (orgsAsync.hasError || globalCatsAsync.hasError) {
      return const Center(child: Text('Could not load the dashboard.'));
    }
    if (!orgsAsync.hasValue || !globalCatsAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final orgs = orgsAsync.asData!.value;
    final globalCats = globalCatsAsync.asData!.value;

    final int totalOrgs = orgs.length;
    final int activeOrgs = orgs.where((o) => o.isActive).length;
    final int inactiveOrgs = orgs.where((o) => !o.isActive).length;
    final int totalGlobalCats = globalCats.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'PLATFORM OVERVIEW',
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),

        // ---- Count cards (two per row) ----
        _cardRow(
          _StatCard(
            label: 'Total Organizations',
            value: totalOrgs,
            onTap: () => onOpenOrganizations('all'),
          ),
          _StatCard(
            label: 'Active Organizations',
            value: activeOrgs,
            color: Colors.green,
            onTap: () => onOpenOrganizations('active'),
          ),
        ),
        const SizedBox(height: 12),
        _cardRow(
          _StatCard(
            label: 'Inactive Organizations',
            value: inactiveOrgs,
            color: Colors.grey,
            onTap: () => onOpenOrganizations('inactive'),
          ),
          _StatCard(
            label: 'Global Categories',
            value: totalGlobalCats,
            color: Colors.indigo,
            onTap: onOpenCategories,
          ),
        ),
      ],
    );
  }

  // Two cards side by side, always the same height.
  Widget _cardRow(Widget left, Widget right) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// One count card: small grey label, big number. Tap to open its list.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.onTap,
    this.color,
  });

  final String label;
  final int value;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 6),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
