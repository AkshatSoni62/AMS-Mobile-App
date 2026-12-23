import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/asset_status_pill.dart';
import '../../../core/widgets/info_card.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/asset_type_viewmodel.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import 'request_asset_dialog.dart';

/// Details of an available asset (view only).
class AvailableAssetDetailsScreen extends ConsumerWidget {
  const AvailableAssetDetailsScreen({super.key, required this.asset});

  final Asset asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authViewModelProvider).session;
    final String orgId = session?.orgId ?? '';

    // Find its category and type.
    final globalCats =
        ref.watch(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final orgCats =
        ref.watch(orgCategoriesProvider(orgId)).asData?.value ??
        <AssetCategory>[];
    AssetCategory? category;
    for (final c in [...globalCats, ...orgCats]) {
      if (c.id == asset.categoryId) category = c;
    }
    final types =
        ref.watch(orgAssetTypesProvider(orgId)).asData?.value ?? <AssetType>[];
    AssetType? type;
    for (final t in types) {
      if (t.id == asset.typeId) type = t;
    }

    final String location =
        (asset.location == null || asset.location!.isEmpty)
        ? '-'
        : asset.location!;

    return Scaffold(
      appBar: AppBar(title: Text(asset.assetCode)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  asset.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              AssetStatusPill(status: asset.status),
            ],
          ),
          if (asset.imageUrl != null && asset.imageUrl!.isNotEmpty) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(asset.imageUrl!, fit: BoxFit.cover),
              ),
            ),
          ],
          const SizedBox(height: 16),
          InfoCard(
            title: 'Asset Information',
            children: [
              InfoRow(label: 'Organization', value: session?.orgName ?? ''),
              InfoRow(label: 'Category', value: category?.name ?? 'Not available'),
              InfoRow(label: 'Type', value: type?.name ?? 'Not available'),
              InfoRow(label: 'Location', value: location),
              InfoRow(
                label: 'Added by',
                value: asset.createdBy?.name ?? '-',
              ),
            ],
          ),
          const SizedBox(height: 16),
          InfoCard(
            title: 'Specifications',
            children: _attributeRows(category, type),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => requestAsset(context, ref, asset, type?.name),
            child: const Text('Request'),
          ),
        ],
      ),
    );
  }

  List<Widget> _attributeRows(AssetCategory? category, AssetType? type) {
    final List<AttributeDef> attributes = [];
    if (category != null) attributes.addAll(category.attributes);
    if (type != null) attributes.addAll(type.customAttributes);

    final List<Widget> rows = [];
    for (final a in attributes) {
      final value = asset.values[a.id];
      if (!a.isActive && value == null) continue;
      rows.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            value == null ? '-' : value.toString(),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(a.label),
        ),
      );
    }
    if (rows.isEmpty) rows.add(const Text('No specifications added.'));
    return rows;
  }
}
