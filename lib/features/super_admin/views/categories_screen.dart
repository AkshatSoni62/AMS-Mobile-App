import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../viewmodels/category_viewmodel.dart';
import 'category_details_screen.dart';
import 'category_form_screen.dart';
import 'category_status_dialog.dart';

/// The list of all global categories.
/// Every card shows two buttons: Edit and Deactivate.
/// Tapping the top part of a card opens the details screen.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  // Opens the form to ADD a new category.
  void _openAddForm(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CategoryFormScreen()),
    );
  }

  // Opens the form to EDIT an existing category.
  void _openEditForm(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryFormScreen(category: category)),
    );
  }

  // Opens the details screen.
  void _openDetails(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryDetailsScreen(categoryId: category.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The live list from Firestore (loading, error, or data).
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load categories.\n$error',
                textAlign: TextAlign.center),
          ),
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return const Center(child: Text('No categories yet.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    // Top part: name and counts. Tap to open details.
                    ListTile(
                      title: Text(
                        category.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${category.attributes.length} attributes · '
                        '${category.suggestedTypes.length} suggested types',
                      ),
                      trailing: StatusPill(active: category.isActive),
                      onTap: () => _openDetails(context, category),
                    ),

                    // Bottom part: the two action buttons.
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
                          icon: Icon(
                            category.isActive
                                ? Icons.block_outlined
                                : Icons.check_circle_outline,
                          ),
                          label: Text(
                            category.isActive ? 'Deactivate' : 'Reactivate',
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
