import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import '../../super_admin/views/category_details_screen.dart';
import '../../super_admin/views/category_form_screen.dart';
import '../../super_admin/views/category_status_dialog.dart';

/// Org Admin "Categories" tab. Two sections:
///  1. Our organization's categories: add, edit, deactivate.
///  2. Global categories (made by the Super Admin): view only.
class OrgCategoriesScreen extends ConsumerWidget {
  const OrgCategoriesScreen({super.key});

  void _openAddForm(BuildContext context, String orgId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryFormScreen(orgId: orgId)),
    );
  }

  void _openEditForm(BuildContext context, AssetCategory c, String orgId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryFormScreen(category: c, orgId: orgId),
      ),
    );
  }

  void _openDetails(
    BuildContext context,
    AssetCategory c,
    String orgId, {
    required bool canEdit,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryDetailsScreen(
          categoryId: c.id,
          orgId: orgId,
          canEdit: canEdit,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Which organization does this Org Admin belong to?
    final session = ref.watch(authViewModelProvider).session;
    final String? orgId = session?.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    // Two live lists: global ones, and this organization's own.
    final globalAsync = ref.watch(categoriesProvider);
    final orgAsync = ref.watch(orgCategoriesProvider(orgId));

    if (globalAsync.hasError || orgAsync.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load categories.\n${globalAsync.error ?? orgAsync.error}',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (!globalAsync.hasValue || !orgAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final orgCategories = orgAsync.asData?.value ?? <AssetCategory>[];
    // Organizations only see global categories that are still active.
    final globalCategories = (globalAsync.asData?.value ?? <AssetCategory>[])
        .where((c) => c.isActive)
        .toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddForm(context, orgId),
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // ---------- Section 1: our organization ----------
          Text('Our organization categories',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (orgCategories.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('None yet. Tap "Add category" to create one.'),
            ),
          for (final category in orgCategories)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  ListTile(
                    title: Text(category.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${category.attributes.length} attributes · '
                      '${category.suggestedTypes.length} suggested types',
                    ),
                    trailing: StatusPill(active: category.isActive),
                    onTap: () =>
                        _openDetails(context, category, orgId, canEdit: true),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => _openEditForm(context, category, orgId),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            confirmCategoryStatusChange(context, ref, category),
                        icon: Icon(category.isActive
                            ? Icons.block_outlined
                            : Icons.check_circle_outline),
                        label: Text(
                            category.isActive ? 'Deactivate' : 'Reactivate'),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ],
              ),
            ),

          // ---------- Section 2: global (read-only) ----------
          const SizedBox(height: 16),
          Text('Global categories (from the platform)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (globalCategories.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No global categories.'),
            ),
          for (final category in globalCategories)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(category.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${category.attributes.length} attributes · '
                  '${category.suggestedTypes.length} suggested types',
                ),
                trailing: const Chip(label: Text('Global')),
                // canEdit false: an Org Admin cannot change global categories
                onTap: () =>
                    _openDetails(context, category, orgId, canEdit: false),
              ),
            ),
        ],
      ),
    );
  }
}
