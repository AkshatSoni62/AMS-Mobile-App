import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/asset_status_pill.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../org_admin/viewmodels/asset_type_viewmodel.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import '../../../core/date_text.dart';
import '../../../core/widgets/label_pill.dart';
import '../../../data/models/asset_request.dart';
import '../viewmodels/available_assets_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import 'withdraw_request.dart';
import 'available_asset_details_screen.dart';
import 'request_asset_dialog.dart';

/// The available assets of my organization, loaded page by page.
/// More assets load when you scroll near the end (or tap "Load more").
class AvailableAssetsList extends ConsumerStatefulWidget {
  const AvailableAssetsList({super.key});

  @override
  ConsumerState<AvailableAssetsList> createState() =>
      _AvailableAssetsListState();
}

class _AvailableAssetsListState extends ConsumerState<AvailableAssetsList> {
  final _scroll = ScrollController();
  String? _categoryId; // chosen filter. null = all categories

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // Load the first page (after the first build).
    Future.microtask(() {
      ref.read(availableAssetsProvider.notifier).loadFirstPage();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Near the end of the list: load the next page.
  void _onScroll() {
    final bool nearEnd =
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 300;
    if (nearEnd) {
      ref.read(availableAssetsProvider.notifier).loadMore();
    }
  }

  Future<void> _reload() {
    return ref
        .read(availableAssetsProvider.notifier)
        .loadFirstPage(categoryId: _categoryId);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(availableAssetsProvider);
    final session = ref.watch(authViewModelProvider).session;
    final String? orgId = session?.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    // ---- Names for the cards and the filter ----
    final types =
        ref.watch(orgAssetTypesProvider(orgId)).asData?.value ?? <AssetType>[];
    final globalCats =
        ref.watch(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final orgCats =
        ref.watch(orgCategoriesProvider(orgId)).asData?.value ??
        <AssetCategory>[];

    final Map<String, String> typeNames = {};
    for (final t in types) {
      typeNames[t.id] = t.name;
    }
    final Map<String, String> categoryNames = {};
    for (final c in [...globalCats, ...orgCats]) {
      categoryNames[c.id] = c.name;
    }

    // Filter lists: only MY organization's types, and the global + my
    // organization's categories (active ones).
    final List<PickItem> categoryItems = [
      for (final c in [...globalCats, ...orgCats])
        if (c.isActive) PickItem(c.id, c.name),
    ];

    final assets = state.assets;

    // My "new asset" requests. An asset I already asked for can not be
    // requested again (withdraw the request first).
    final allMine =
        ref.watch(myRequestsProvider(orgId)).asData?.value ?? <AssetRequest>[];
    final myNew = [
      for (final r in allMine)
        if (r.type == 'new') r,
    ];
    final Set<String> requestedIds = {
      for (final r in myNew)
        if (r.isPending) r.assetId,
    };

    // The list has: 1 header + the cards + 1 footer.
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: assets.length + 2,
        itemBuilder: (context, index) {
          // ---------- Header: filter + title ----------
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SearchPickerField(
                  label: 'Filter by Category',
                  valueText: _categoryId == null
                      ? 'All Categories'
                      : (categoryNames[_categoryId] ?? 'Unknown'),
                  onTap: () async {
                    final id = await pickWithSearch(
                      context,
                      title: 'categories',
                      allLabel: 'All Categories',
                      items: categoryItems,
                    );
                    if (id == null) return; // closed without choosing
                    setState(() => _categoryId = id.isEmpty ? null : id);
                    _reload();
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'AVAILABLE ASSETS (${session?.orgName ?? ''})'.toUpperCase(),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
              ],
            );
          }

          // ---------- Footer: loading, error, load more, or empty ----------
          if (index == assets.length + 1) {
            return Column(
              children: [_footer(state, assets.isEmpty), _myRequests(myNew)],
            );
          }

          // ---------- One asset card ----------
          final asset = assets[index - 1];
          return _assetCard(
            asset,
            typeNames,
            categoryNames,
            requestedIds.contains(asset.id),
          );
        },
      ),
    );
  }

  // The bottom of the list.
  Widget _footer(AvailableAssetsState state, bool isEmpty) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.error != null) {
      return Column(
        children: [
          Text(state.error!),
          TextButton(onPressed: _reload, child: const Text('Try again')),
        ],
      );
    }
    if (isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('No assets are available right now.')),
      );
    }
    if (state.hasMore) {
      return TextButton(
        onPressed: () => ref.read(availableAssetsProvider.notifier).loadMore(),
        child: const Text('Load more'),
      );
    }
    return const SizedBox(height: 8);
  }

  // "My Asset Requests": the status of the assets I asked for.
  Widget _myRequests(List<AssetRequest> mine) {
    if (mine.isEmpty) return const SizedBox.shrink();
    final bool saving = ref.watch(requestActionsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text('MY ASSET REQUESTS'),
        ),
        const SizedBox(height: 8),
        for (final r in mine)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                ListTile(
                  title: Text('${r.assetName} (${r.assetCode})'),
                  subtitle: Text(
                    'Requested: ${dateText(r.createdAt)}'
                    '${r.status == 'approved' ? '\nApproved by ${r.handledBy?.name ?? '-'}' : ''}',
                  ),
                  trailing: LabelPill(
                    text: r.status == 'approved'
                        ? 'Approved'
                        : r.status == 'rejected'
                        ? 'Rejected'
                        : 'Pending',
                    color: r.status == 'approved'
                        ? Colors.green
                        : r.status == 'rejected'
                        ? Colors.red
                        : Colors.orange,
                  ),
                ),
                // A pending request can be withdrawn (then I can ask again).
                if (r.isPending)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => withdrawRequest(context, ref, r),
                      child: const Text('Withdraw request'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // Name, code, category, type, status and the two buttons (built later).
  Widget _assetCard(
    Asset asset,
    Map<String, String> typeNames,
    Map<String, String> categoryNames,
    bool requested,
  ) {
    final String category = categoryNames[asset.categoryId] ?? 'Unknown';
    final String type = typeNames[asset.typeId] ?? 'Unknown';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${asset.assetCode} · $category · $type',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                AssetStatusPill(status: asset.status),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AvailableAssetDetailsScreen(asset: asset),
                  ),
                );
              },
              child: const Text('View Details'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              // Already requested: disabled until withdrawn.
              onPressed: requested
                  ? null
                  : () => requestAsset(context, ref, asset, type),
              child: Text(requested ? 'Requested' : 'Request'),
            ),
          ],
        ),
      ),
    );
  }
}
