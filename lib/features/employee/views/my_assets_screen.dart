import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/widgets/asset_status_pill.dart';
import '../../../data/models/allocation.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/user_session.dart';
import '../viewmodels/my_asset_viewmodel.dart';
import 'my_asset_details_screen.dart';

/// Employee "My Assets" tab: the assets assigned to me.
class MyAssetsScreen extends ConsumerWidget {
  const MyAssetsScreen({super.key, required this.session});

  final UserSession session;

  // When did I get this asset? (my newest allocation row of this asset)
  DateTime? _assignedOn(Asset asset, List<Allocation> myRows) {
    for (final row in myRows) {
      if (row.assetId == asset.id) return row.createdAt;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? orgId = session.orgId;
    if (orgId == null) {
      return const Center(child: Text('No organization found.'));
    }

    final assetsAsync = ref.watch(myAssetsProvider(orgId));
    final myRows =
        ref.watch(myAllocationsProvider(orgId)).asData?.value ??
        <Allocation>[];

    if (assetsAsync.hasError) {
      return Center(child: Text('Could not load assets.\n${assetsAsync.error}'));
    }
    if (!assetsAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final assets = assetsAsync.asData?.value ?? <Asset>[];
    if (assets.isEmpty) {
      return const Center(child: Text('No assets are assigned to you yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: assets.length,
      itemBuilder: (context, index) {
        final asset = assets[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Text(
              asset.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${asset.assetCode} · ${session.orgName ?? ''}\n'
              'Assigned on ${dateText(_assignedOn(asset, myRows))}',
            ),
            isThreeLine: true,
            trailing: AssetStatusPill(status: asset.status),
            // Tap a card to see the details of that asset.
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MyAssetDetailsScreen(
                    orgId: orgId,
                    assetId: asset.id,
                    orgName: session.orgName ?? '',
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
