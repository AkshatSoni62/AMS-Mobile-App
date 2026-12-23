import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/asset_status_pill.dart';
import '../../../data/models/asset.dart';
import '../../org_admin/viewmodels/asset_viewmodel.dart';
import '../../org_admin/views/asset_details_screen.dart';

/// View-only list of all assets of ONE organization.
class OrganizationAssetsScreen extends ConsumerWidget {
  const OrganizationAssetsScreen({super.key, required this.orgId});

  final String orgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orgAssetsProvider(orgId));

    Widget body;
    if (async.hasError) {
      body = Center(child: Text('Could not load.\n${async.error}'));
    } else if (!async.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final assets = async.asData!.value;
      body = assets.isEmpty
          ? const Center(child: Text('No assets yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: assets.length,
              itemBuilder: (context, index) => _card(context, assets[index]),
            );
    }

    return Scaffold(appBar: AppBar(title: const Text('Assets')), body: body);
  }

  Widget _card(BuildContext context, Asset a) {
    String holder = 'Not assigned';
    if (a.isGeneral) holder = 'General asset';
    if (a.assignedTo != null) holder = 'Assigned to ${a.assignedTo!.name}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(
          a.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${a.assetCode}\n$holder'),
        isThreeLine: true,
        trailing: AssetStatusPill(status: a.status),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AssetDetailsScreen(orgId: orgId, assetId: a.id),
          ),
        ),
      ),
    );
  }
}
