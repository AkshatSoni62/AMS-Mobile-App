import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../viewmodels/asset_type_viewmodel.dart';
import 'type_name_dialog.dart';
import 'type_attributes_screen.dart';

/// Opens when you tap a category.
/// Shows: the category's default attributes
/// and this organization's own asset types inside the category.
class CategoryTypesScreen extends ConsumerWidget {
  const CategoryTypesScreen({
    super.key,
    required this.category,
    required this.orgId,
    this.canEdit = true,

  });

  final AssetCategory category;
  final String orgId;

  final bool canEdit; // false for Super Admin

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Adds a type, unless a type with the same name already exists here.
  Future<void> _addType(
      BuildContext context,
      WidgetRef ref,
      List<AssetType> typesHere,
      String name,
      ) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;

    final alreadyExists = typesHere.any(
          (t) => t.name.toLowerCase() == cleanName.toLowerCase(),
    );
    if (alreadyExists) {
      _showMessage(context, '"$cleanName" already exists in this category.');
      return;
    }

    // addType returns the error message, or null when it worked.
    final String? error = await ref
        .read(assetTypeActionsProvider.notifier)
        .addType(
      orgId: orgId,
      categoryId: category.id,
      name: cleanName,
    );

    if (!context.mounted) return;
    _showMessage(context, error ?? '"$cleanName" added.');
  }

  // Asks for a name in a popup, then adds a custom type.
  Future<void> _addCustomType(
      BuildContext context,
      WidgetRef ref,
      List<AssetType> typesHere,
      ) async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (_) => const TypeNameDialog(),
    );
    if (name == null || !context.mounted) return;
    await _addType(context, ref, typesHere, name);
  }

  Future<void> _toggleStatus(
      BuildContext context,
      WidgetRef ref,
      AssetType type,
      ) async {
    final String? error = await ref
        .read(assetTypeActionsProvider.notifier)
        .setStatus(
      orgId: orgId,
      typeId: type.id,
      status: type.isActive ? 'inactive' : 'active',
    );
    if (error != null && context.mounted) {
      _showMessage(context, error);
    }
  }

  void _openAttributes(BuildContext context, AssetType type) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TypeAttributesScreen(
          orgId: orgId,
          category: category,
          typeId: type.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typesAsync = ref.watch(orgAssetTypesProvider(orgId));

    // Only the types that belong to THIS category.
    final allTypes = typesAsync.asData?.value ?? <AssetType>[];
    final typesHere = allTypes
        .where((t) => t.categoryId == category.id)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(category.name)),
      floatingActionButton: canEdit && category.isActive
          ? FloatingActionButton.extended(
        onPressed: () => _addCustomType(context, ref, typesHere),
        icon: const Icon(Icons.add),
        label: const Text('Add type'),
      )
          : null,
      body: Builder(
        builder: (context) {
          if (typesAsync.hasError) {
            return Center(
              child: Text('Could not load types.\n${typesAsync.error}'),
            );
          }
          if (!typesAsync.hasValue) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              // ---------- 1. Default attributes (read only) ----------
              Text(
                'Default attributes',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              const Text(
                'Every asset in this category has these fields. (* = required)',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in category.attributes.where((a) => a.isActive))
                    Chip(label: Text(a.required ? '${a.label} *' : a.label)),
                ],
              ),
              if (category.attributes.where((a) => a.isActive).isEmpty)
                const Text('None'),
              const SizedBox(height: 24),

              // ---------- 2. Our asset types ----------
              Text(
                'Our asset types',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (typesHere.isEmpty)
                const Text(
                  'None yet. Tap "Add type" to create one.',
                ),
              for (final type in typesHere)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(
                          type.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${type.customAttributes.length} custom attributes',
                        ),
                        trailing: StatusPill(active: type.isActive),
                        onTap: canEdit ? () => _openAttributes(context, type) : null,
                      ),
                      if(canEdit)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _openAttributes(context, type),
                            icon: const Icon(Icons.list_alt_outlined),
                            label: const Text('Details'),
                          ),
                          TextButton.icon(
                            onPressed: () => _toggleStatus(context, ref, type),
                            icon: Icon(
                              type.isActive
                                  ? Icons.block_outlined
                                  : Icons.check_circle_outline,
                            ),
                            label: Text(
                              type.isActive ? 'Deactivate' : 'Reactivate',
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
