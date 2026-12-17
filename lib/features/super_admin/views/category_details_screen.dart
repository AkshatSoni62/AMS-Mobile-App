import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../viewmodels/category_viewmodel.dart';
import 'category_form_screen.dart';
import 'category_status_dialog.dart';

/// Everything about ONE category, with Edit and Deactivate buttons.
/// We only receive the category's id and look it up in the live list,
/// so this screen refreshes by itself after you edit.
class CategoryDetailsScreen extends ConsumerWidget {
  const CategoryDetailsScreen({super.key, required this.categoryId});

  final String categoryId;

  // Go through the list and return the category with our id.
  AssetCategory? _findCategory(List<AssetCategory> categories) {
    for (final category in categories) {
      if (category.id == categoryId) {
        return category;
      }
    }
    return null; // not found
  }

  void _openEditForm(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryFormScreen(category: category)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Latest list of categories (empty while still loading).
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final category = _findCategory(categories);

    // Not found yet: show a loading spinner.
    if (category == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // true while a save is running (used to disable the button).
    final bool isSaving = ref.watch(categoryActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(category.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openEditForm(context, category),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---- Basic info ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(active: category.isActive),
                  const SizedBox(height: 12),
                  Text(
                    (category.description == null ||
                            category.description!.isEmpty)
                        ? 'No description'
                        : category.description!,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ---- Default attributes ----
          Text('Default attributes',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (category.attributes.isEmpty) const Text('No attributes yet.'),
          for (final attribute in category.attributes)
            Card(
              child: ListTile(
                title: Text(attribute.label),
                subtitle: Text(attribute.dataTypeLabel),
                trailing: Chip(
                  label: Text(
                    !attribute.isActive
                        ? 'Inactive'
                        : (attribute.required ? 'Required' : 'Optional'),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),

          // ---- Suggested asset types ----
          Text('Suggested asset types',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (category.suggestedTypes.isEmpty)
            const Text('No suggested types.'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in category.suggestedTypes)
                Chip(label: Text(type.name)),
            ],
          ),
          const SizedBox(height: 32),

          // ---- Buttons ----
          FilledButton.icon(
            onPressed: () => _openEditForm(context, category),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit category'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: isSaving
                ? null
                : () => confirmCategoryStatusChange(context, ref, category),
            icon: Icon(category.isActive
                ? Icons.block_outlined
                : Icons.check_circle_outline),
            label: Text(
              category.isActive ? 'Deactivate category' : 'Reactivate category',
            ),
          ),
        ],
      ),
    );
  }
}
