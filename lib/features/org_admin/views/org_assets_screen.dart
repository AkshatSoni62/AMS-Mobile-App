import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/asset_status_pill.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_type.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/asset_type_viewmodel.dart';
import '../viewmodels/asset_viewmodel.dart';
import 'asset_details_screen.dart';
import 'asset_form_screen.dart';

/// "Assets" tab: list of all assets of the organization, with search and
/// filters. Used by Org Admin and Asset Manager.
class OrgAssetsScreen extends ConsumerStatefulWidget {
  const OrgAssetsScreen({super.key, this.initialFilter = 'all'});

  /// Which filter button is selected when the screen opens
  /// (the dashboard cards use this).
  final String initialFilter;

  @override
  ConsumerState<OrgAssetsScreen> createState() => _OrgAssetsScreenState();
}

class _OrgAssetsScreenState extends ConsumerState<OrgAssetsScreen> {
  String _search = ''; // text typed in the search box
  late String _filter = widget.initialFilter; // all | available | allocated | underMaintenance | general

  // The filter buttons: stored value -> text shown.
  static const _filters = {
    'all': 'All',
    'available': 'Available',
    'allocated': 'Assigned',
    'underMaintenance': 'Maintenance',
    'general': 'General',
  };

  // Does this asset match the chosen filter?
  bool _matchesFilter(Asset a) {
    if (_filter == 'all') return true;
    if (_filter == 'general') return a.isGeneral;
    return a.status == _filter;
  }

  // Does this asset match the search text?
  bool _matchesSearch(Asset a, String typeName) {
    final text = _search.trim().toLowerCase();
    if (text.isEmpty) return true;
    return a.name.toLowerCase().contains(text) ||
        a.assetCode.toLowerCase().contains(text) ||
        typeName.toLowerCase().contains(text) ||
        (a.assignedTo?.name.toLowerCase().contains(text) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final String? orgId = ref.watch(authViewModelProvider).session?.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    final assetsAsync = ref.watch(orgAssetsProvider(orgId));
    final types = ref.watch(orgAssetTypesProvider(orgId)).asData?.value ?? <AssetType>[];

    // Map: type id -> type name (to show "Monitor" on each card)
    final Map<String, String> typeNames = {};
    for (final t in types) {
      typeNames[t.id] = t.name;
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AssetFormScreen(orgId: orgId)),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Add asset'),
      ),
      body: Column(
        children: [
          // ---------- Search box ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search name, code, type or person',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
          ),

          // ---------- Filter buttons ----------
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _filter == entry.key,
                      onSelected: (_) => setState(() => _filter = entry.key),
                    ),
                  ),
              ],
            ),
          ),

          // ---------- The list ----------
          Expanded(
            child: Builder(
              builder: (context) {
                if (assetsAsync.hasError) {
                  return Center(child: Text('Could not load assets.\n${assetsAsync.error}'));
                }
                if (!assetsAsync.hasValue) {
                  return const Center(child: CircularProgressIndicator());
                }

                final all = assetsAsync.asData?.value ?? <Asset>[];
                final shown = all
                    .where((a) => _matchesFilter(a))
                    .where((a) => _matchesSearch(a, typeNames[a.typeId] ?? ''))
                    .toList();

                if (all.isEmpty) {
                  return const Center(
                    child: Text('No assets yet. Tap "Add asset" to register one.'),
                  );
                }
                if (shown.isEmpty) {
                  return const Center(child: Text('No assets match your search.'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final asset = shown[index];
                    final typeName = typeNames[asset.typeId] ?? 'Unknown type';

                    // Second line: who has it, or that it is a general asset.
                    String line2;
                    if (asset.isGeneral) {
                      line2 = asset.location == null || asset.location!.isEmpty
                          ? 'General asset'
                          : 'General asset · ${asset.location}';
                    } else if (asset.assignedTo != null) {
                      line2 = 'Assigned to ${asset.assignedTo!.name}';
                    } else {
                      line2 = 'Not assigned';
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(asset.name,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${asset.assetCode} · $typeName\n$line2'),
                        isThreeLine: true,
                        trailing: AssetStatusPill(status: asset.status),
                        // Tap a card to see the details of that asset.
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AssetDetailsScreen(
                                orgId: orgId,
                                assetId: asset.id,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
