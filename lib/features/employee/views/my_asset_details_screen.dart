import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/asset_status_pill.dart';
import '../../../core/widgets/info_card.dart';
import '../../../data/models/allocation.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../org_admin/viewmodels/asset_type_viewmodel.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import '../viewmodels/my_asset_viewmodel.dart';

/// Details of one of MY assets (view only).
/// We receive only the asset id and find the asset in my live list.
class MyAssetDetailsScreen extends ConsumerWidget {
  const MyAssetDetailsScreen({
    super.key,
    required this.orgId,
    required this.assetId,
    required this.orgName,
  });

  final String orgId;
  final String assetId;
  final String orgName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ---- 1. Find this asset in my list ----
    final assetsAsync = ref.watch(myAssetsProvider(orgId));
    final myAssets = assetsAsync.asData?.value ?? <Asset>[];

    Asset? found;
    for (final a in myAssets) {
      if (a.id == assetId) found = a;
    }
    if (found == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Asset Details')),
        body: Center(
          child: assetsAsync.hasValue
              ? const Text('This asset is no longer assigned to you.')
              : const CircularProgressIndicator(),
        ),
      );
    }
    final Asset asset = found; // from here on it is never null

    // ---- 2. Its category and type ----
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

    // ---- 3. MY history rows of this asset (newest first) ----
    final allMyRows =
        ref.watch(myAllocationsProvider(orgId)).asData?.value ??
        <Allocation>[];
    final List<Allocation> history = [];
    Allocation? currentRow; // the row that is still "active"
    for (final row in allMyRows) {
      if (row.assetId != asset.id) continue;
      history.add(row);
      if (row.isActive) currentRow = row;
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
          // ---------- Name and status ----------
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

          // ---------- Details ----------
          InfoCard(
            title: 'Asset Information',
            children: [
              InfoRow(label: 'Organization', value: orgName),
              InfoRow(label: 'Category', value: category?.name ?? 'Not available'),
              InfoRow(label: 'Type', value: type?.name ?? 'Not available'),
              InfoRow(label: 'Location', value: location),
              InfoRow(
                label: 'Added by',
                value: asset.createdBy?.name ?? '-',
              ),
              if (currentRow != null) ...[
                InfoRow(
                  label: 'Given by',
                  value: currentRow.createdBy?.name ?? '-',
                ),
                InfoRow(
                  label: 'Given on',
                  value: dateText(currentRow.createdAt),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // ---------- Attributes ----------
          InfoCard(
            title: 'Specifications',
            children: _attributeRows(asset, category, type),
          ),
          const SizedBox(height: 16),

          // ---------- My history ----------
          InfoCard(
            title: 'My history with this asset',
            children: [
              for (final h in history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    h.type == 'transfer'
                        ? 'Transferred to you'
                        : 'Assigned to you',
                  ),
                  subtitle: Text(_historyText(h)),
                  trailing: Chip(label: Text(h.isActive ? 'Current' : 'Returned')),
                ),
            ],
          ),
          const SizedBox(height: 24),

          // ---------- Request return (built later) ----------
          const FilledButton(
            onPressed: null, // null = disabled button
            child: Text('Request return'),
          ),
        ],
      ),
    );
  }

  // The text under one history row.
  String _historyText(Allocation h) {
    String text = '${dateText(h.createdAt)} · By ${h.createdBy?.name ?? '-'}';
    if (!h.isActive) {
      text += '\nReturned ${dateText(h.returnedAt)}';
    }
    return text;
  }

  // Attribute value (big) with its label below. Inactive ones are shown too.
  List<Widget> _attributeRows(
    Asset asset,
    AssetCategory? category,
    AssetType? type,
  ) {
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
