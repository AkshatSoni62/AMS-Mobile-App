import 'package:ams_app/features/org_admin/views/category_types_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../org_admin/viewmodels/asset_type_viewmodel.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../viewmodels/category_viewmodel.dart';
import '../viewmodels/organization_viewmodel.dart';
import 'category_details_screen.dart';
import 'category_form_screen.dart';
import 'category_status_dialog.dart';


/// Super Admin "Categories" tab. Two sections:
///  1. Global categories: add, edit, deactivate.
///  2. Organization categories (made by Org Admins): view only.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  void _openAddForm(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CategoryFormScreen()),
    );
  }

  void _openEditForm(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryFormScreen(category: category)),
    );
  }

  void _openGlobalDetails(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryDetailsScreen(categoryId: category.id),
      ),
    );
  }

  // Organization categories are view only: canEdit = false.
  // Organization categories are view only.
  void _openOrgDetails(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryTypesScreen(
          category: category,
          orgId: category.orgId!,
          canEdit: false,
        ),
      ),
    );
  }
  int _detailCount(WidgetRef ref, AssetCategory category) {
    var count = category.attributes.length;
    if (category.orgId == null) return count;

    final types =
        ref.watch(orgAssetTypesProvider(category.orgId!)).asData?.value ?? [];
    for (final t in types) {
      if (t.categoryId == category.id) count += t.customAttributes.length;
    }
    return count;
  }
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Three live lists: global categories, organization categories,
    // and organizations (only to show each organization's name).
    final globalAsync = ref.watch(categoriesProvider);
    final orgCatsAsync = ref.watch(allOrgCategoriesProvider);
    final orgsAsync = ref.watch(organizationsProvider);


    if (globalAsync.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load categories.\n${globalAsync.error}',
              textAlign: TextAlign.center),
        ),
      );
    }
    if (!globalAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final globalCategories = globalAsync.asData?.value ?? <AssetCategory>[];
    final orgCategories = orgCatsAsync.asData?.value ?? <AssetCategory>[];

    // Make a map: organization id -> organization name.
    final Map<String, String> orgNames = {};
    for (final org in orgsAsync.asData?.value ?? []) {
      orgNames[org.id] = org.name;
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // ---------- Section 1: global categories ----------
          Text('Global categories',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (globalCategories.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No global categories yet.'),
            ),
          for (final category in globalCategories)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  ListTile(
                    title: Text(category.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${category.attributes.length} details',
                    ),
                    trailing: StatusPill(active: category.isActive),
                    onTap: () => _openGlobalDetails(context, category),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => _openEditForm(context, category),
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

          // ---------- Section 2: organization categories (view only) ----------
          const SizedBox(height: 16),
          Text('Organization categories (view only)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (orgCatsAsync.hasError)
            Text('Could not load organization categories.\n${orgCatsAsync.error}')
          else if (!orgCatsAsync.hasValue)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Loading...'),
            )
          else if (orgCategories.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No organization has added a category yet.'),
              ),
          for (final category in orgCategories)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(category.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),

                // shows which organization owns it
                subtitle: Text(
                  '${orgNames[category.orgId] ?? category.orgId ?? 'Unknown organization'}'
                      ' . ${_detailCount(ref,category)} details',
                ),
                trailing: StatusPill(active: category.isActive),
                onTap: () => _openOrgDetails(
                  context,
                  category,
             //     orgNames[category.orgId],
                ),
              ),
            ),
        ],
      ),
    );
  }
}