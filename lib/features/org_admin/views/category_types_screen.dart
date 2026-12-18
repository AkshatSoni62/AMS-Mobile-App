import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../viewmodels/asset_type_viewmodel.dart';
import 'type_name_dialog.dart';
import 'type_attributes_screen.dart';

/// Opens when you tap a category.
/// Shows: the category's default attributes, suggested types (tap to add),
/// and this organization's own asset types inside the category.
class CategoryTypesScreen extends ConsumerWidget {
  const CategoryTypesScreen({
    super.key,
    required this.category,
    required this.orgId,
  });

  final AssetCategory category;
  final String orgId;

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Adds a type, unless a type with the same name already exists here.
  Future<void> _addType(
    BuildContext context,
    WidgetRef ref,
    List<AssetType> typesHere,
    String name,
    String source, // "suggested" or "custom"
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

    final result = await ref
        .read(assetTypeActionsProvider.notifier)
        .addType(
          orgId: orgId,
          categoryId: category.id,
          name: cleanName,
          source: source,
        );

    if (!context.mounted) return;
    _showMessage(context, result.error ?? '"$cleanName" added.');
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
    await _addType(context, ref, typesHere, name, 'custom');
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
      floatingActionButton: category.isActive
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

          // Suggested types that this organization has not added yet.
          final notAddedYet = category.suggestedTypes.where((s) {
            return !typesHere.any(
              (t) => t.name.toLowerCase() == s.name.toLowerCase(),
            );
          }).toList();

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

              // ---------- 2. Suggested types ----------
              if (category.suggestedTypes.isNotEmpty) ...[
                Text(
                  'Suggested types',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                const Text('Tap one to add it to your organization.'),
                const SizedBox(height: 8),
                if (notAddedYet.isEmpty)
                  const Text('All suggested types are added.'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in notAddedYet)
                      ActionChip(
                        label: Text('+ ${s.name}'),
                        onPressed: category.isActive
                            ? () => _addType(
                                context,
                                ref,
                                typesHere,
                                s.name,
                                'suggested',
                              )
                            : null,
                      ),
                  ],
                ),
                const SizedBox(height: 24),
              ],

              // ---------- 3. Our asset types ----------
              Text(
                'Our asset types',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (typesHere.isEmpty)
                const Text(
                  'None yet. Add one from the suggestions or tap "Add type".',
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
                          '${type.isSuggested ? 'Suggested' : 'Custom'} · '
                          '${type.customAttributes.length} custom attributes',
                        ),
                        trailing: StatusPill(active: type.isActive),
                        onTap: () => _openAttributes(context, type),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _openAttributes(context, type),
                            icon: const Icon(Icons.list_alt_outlined),
                            label: const Text('Attributes'),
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
