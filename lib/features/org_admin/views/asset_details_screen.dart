import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/date_text.dart';
import '../../../core/widgets/asset_status_pill.dart';
import '../../../data/models/allocation.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../../data/models/issue.dart';
import '../../../data/models/org_member.dart';
import '../../../data/models/person_ref.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import '../viewmodels/asset_type_viewmodel.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/issue_viewmodel.dart';
import '../viewmodels/member_viewmodel.dart';
import 'asset_form_screen.dart';
import 'pick_person_sheet.dart';
import 'return_asset_dialog.dart';

/// Details of one asset: info, attributes, history and actions.
/// Used by Org Admin and Asset Manager.
/// We receive only the asset id and find the asset in the live list,
/// so the screen updates by itself after every change.
class AssetDetailsScreen extends ConsumerWidget {
  const AssetDetailsScreen({
    super.key,
    required this.orgId,
    required this.assetId,
  });

  final String orgId;
  final String assetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ---- 1. Find this asset in the list ----
    final assetsAsync = ref.watch(orgAssetsProvider(orgId));
    final allAssets = assetsAsync.asData?.value ?? <Asset>[];

    Asset? found;
    for (final a in allAssets) {
      if (a.id == assetId) found = a;
    }
    if (found == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Asset Details')),
        body: Center(
          child: assetsAsync.hasValue
              ? const Text('This asset was not found.')
              : const CircularProgressIndicator(),
        ),
      );
    }
    final Asset asset = found; // from here on it is never null

    // ---- 2. Its category and type (names and attribute labels) ----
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

    // ---- 3. History rows of THIS asset (the lists are newest first) ----
    final allRows =
        ref.watch(orgAllocationsProvider(orgId)).asData?.value ??
        <Allocation>[];
    final List<Allocation> history = [];
    Allocation? currentRow; // the row that is still "active"
    for (final row in allRows) {
      if (row.assetId != asset.id) continue;
      history.add(row);
      if (row.isActive) currentRow = row;
    }

    final allIssues =
        ref.watch(orgIssuesProvider(orgId)).asData?.value ?? <Issue>[];
    final List<Issue> issues = [];
    for (final issue in allIssues) {
      if (issue.assetId == asset.id) issues.add(issue);
    }

    final saving = ref.watch(assetActionsProvider);
    final members =
        ref.watch(orgMembersProvider(orgId)).asData?.value ?? <OrgMember>[];

    return Scaffold(
      appBar: AppBar(title: Text(asset.assetCode)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header(context, asset),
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
          _infoCard(context, asset, category, type, currentRow),
          const SizedBox(height: 16),
          _attributesCard(context, asset, category, type),
          const SizedBox(height: 16),
          _historyCard(context, asset, history),
          const SizedBox(height: 16),
          _issuesCard(context, issues),
          const SizedBox(height: 16),
          _actions(context, ref, asset, members, saving),
        ],
      ),
    );
  }

  // ===================== Parts of the screen =====================

  // Name, status and the "General" badge.
  Widget _header(BuildContext context, Asset asset) {
    return Row(
      children: [
        Expanded(
          child: Text(
            asset.name,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (asset.isGeneral)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Chip(label: Text('General')),
          ),
        AssetStatusPill(status: asset.status),
      ],
    );
  }

  // Category, type, location, registered by, assigned to / by / on.
  Widget _infoCard(
    BuildContext context,
    Asset asset,
    AssetCategory? category,
    AssetType? type,
    Allocation? currentRow,
  ) {
    String assignedTo;
    if (asset.isGeneral) {
      assignedTo = 'General asset (cannot be assigned)';
    } else if (asset.assignedTo == null) {
      assignedTo = 'Not assigned';
    } else {
      assignedTo = _personText(asset.assignedTo!);
    }

    final String location =
        (asset.location == null || asset.location!.isEmpty)
        ? '-'
        : asset.location!;

    return _card(context, 'Details', [
      _row('Category', category?.name ?? 'Not available'),
      _row('Type', type?.name ?? 'Not available'),
      _row('Location', location),
      _row(
        'Added by',
        asset.createdBy == null ? '-' : _personText(asset.createdBy!),
      ),
      _row('Registered on', dateText(asset.createdAt)),
      _row('Assigned to', assignedTo),
      // These two come from the allocation that is still active.
      if (currentRow != null) ...[
        _row('Given by', currentRow.createdBy?.name ?? '-'),
        _row('Given on', dateText(currentRow.createdAt)),
      ],
    ]);
  }

  // Attribute value (big) with its label and source below, like the prototype.
  Widget _attributesCard(
    BuildContext context,
    Asset asset,
    AssetCategory? category,
    AssetType? type,
  ) {
    final List<Widget> rows = [];

    // Default attributes of the category.
    if (category != null) {
      final String source = category.isGlobal ? 'Super Admin' : 'Organization';
      for (final a in category.attributes) {
        final row = _attributeRow(asset, a, source);
        if (row != null) rows.add(row);
      }
    }
    // Custom attributes of the type.
    if (type != null) {
      for (final a in type.customAttributes) {
        final row = _attributeRow(asset, a, 'Org custom');
        if (row != null) rows.add(row);
      }
    }
    if (rows.isEmpty) rows.add(const Text('No specifications added.'));

    return _card(context, 'Specifications', rows);
  }

  // One attribute. Inactive attributes are shown too, if they have a value.
  Widget? _attributeRow(Asset asset, AttributeDef a, String source) {
    final value = asset.values[a.id];
    if (!a.isActive && value == null) return null;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        value == null ? '-' : value.toString(),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text('${a.label} · $source${a.isActive ? '' : ' · Inactive'}'),
    );
  }

  // Who had the asset, and when.
  Widget _historyCard(
    BuildContext context,
    Asset asset,
    List<Allocation> history,
  ) {
    final List<Widget> rows = [];

    for (final h in history) {
      final String action = h.type == 'transfer'
          ? 'Transferred to'
          : 'Assigned to';

      String details = '${dateText(h.createdAt)} · By ${h.createdBy?.name ?? '-'}';
      if (!h.isActive) {
        details +=
            '\nReturned ${dateText(h.returnedAt)} · By ${h.returnedBy?.name ?? '-'}';
      }
      if (h.remark != null && h.remark!.isNotEmpty) {
        details += '\nRemark: ${h.remark}';
      }

      rows.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('$action ${_personText(h.assignedTo)}'),
          subtitle: Text(details),
          trailing: Chip(label: Text(h.isActive ? 'Current' : 'Returned')),
        ),
      );
    }

    // The first event of every asset.
    rows.add(
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Asset registered'),
        subtitle: Text(
          '${dateText(asset.createdAt)} · By ${asset.createdBy?.name ?? '-'}',
        ),
        trailing: const Chip(label: Text('Created')),
      ),
    );

    return _card(context, 'Asset tracking & history', rows);
  }

  // Issues reported for this asset.
  Widget _issuesCard(BuildContext context, List<Issue> issues) {
    final List<Widget> rows = [];

    if (issues.isEmpty) rows.add(const Text('No issues reported.'));

    for (final issue in issues) {
      rows.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(issue.categoryLabel),
          subtitle: Text(
            '${dateText(issue.createdAt)} · By ${issue.createdBy?.name ?? '-'}\n'
            '${issue.description}',
          ),
          trailing: Chip(label: Text(issue.statusLabel)),
        ),
      );
    }

    return _card(context, 'Issue history', rows);
  }

  // The buttons that fit the current state of the asset.
  Widget _actions(
    BuildContext context,
    WidgetRef ref,
    Asset asset,
    List<OrgMember> members,
    bool saving,
  ) {
    final bool isAvailable = asset.status == 'available';
    final bool canDelete = isAvailable && asset.assignedTo == null;

    final List<Widget> buttons = [
      OutlinedButton(
        onPressed: saving ? null : () => _edit(context, asset),
        child: const Text('Edit'),
      ),
    ];

    if (asset.assignedTo != null) {
      // Somebody holds it: Transfer or Return.
      buttons.add(
        OutlinedButton(
          onPressed: saving
              ? null
              : () => _transfer(context, ref, asset, members),
          child: const Text('Transfer'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: saving ? null : () => _return(context, ref, asset),
          child: const Text('Return'),
        ),
      );
    } else {
      // Nobody holds it: Assign, or change the status.
      if (isAvailable && !asset.isGeneral) {
        buttons.add(
          OutlinedButton(
            onPressed: saving
                ? null
                : () => _assign(context, ref, asset, members),
            child: const Text('Assign'),
          ),
        );
      }
      if (isAvailable) {
        buttons.add(
          OutlinedButton(
            onPressed: saving
                ? null
                : () => _changeStatus(context, ref, asset, 'underMaintenance'),
            child: const Text('Under maintenance'),
          ),
        );
      } else {
        buttons.add(
          OutlinedButton(
            onPressed: saving
                ? null
                : () => _changeStatus(context, ref, asset, 'available'),
            child: const Text('Mark available'),
          ),
        );
      }
      if (asset.status != 'retired') {
        buttons.add(
          OutlinedButton(
            onPressed: saving
                ? null
                : () => _changeStatus(context, ref, asset, 'retired'),
            child: const Text('Retire'),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: buttons),
        if (canDelete) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: saving ? null : () => _delete(context, ref, asset),
            child: const Text('Delete asset'),
          ),
        ],
      ],
    );
  }

  // ===================== Actions =====================

  // Edit uses the same form as "Add asset", filled with this asset.
  void _edit(BuildContext context, Asset asset) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssetFormScreen(orgId: orgId, asset: asset),
      ),
    );
  }

  Future<void> _assign(
    BuildContext context,
    WidgetRef ref,
    Asset asset,
    List<OrgMember> members,
  ) async {
    final PersonRef? person = await pickPerson(context, _people(members, null));
    if (person == null) return;

    final String? error = await ref
        .read(assetActionsProvider.notifier)
        .assign(orgId: orgId, asset: asset, to: person);

    if (!context.mounted) return;
    _showMessage(context, error ?? 'Assigned to ${person.name}.');
  }

  Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    Asset asset,
    List<OrgMember> members,
  ) async {
    final people = _people(members, asset.assignedTo?.uid);
    final PersonRef? person = await pickPerson(context, people);
    if (person == null) return;

    final String? error = await ref
        .read(assetActionsProvider.notifier)
        .transfer(orgId: orgId, asset: asset, to: person);

    if (!context.mounted) return;
    _showMessage(context, error ?? 'Transferred to ${person.name}.');
  }

  Future<void> _return(BuildContext context, WidgetRef ref, Asset asset) async {
    // The popup gives back {status: ..., remark: ...}, or null if cancelled.
    final Map<String, String>? answer = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ReturnAssetDialog(holderName: asset.assignedTo!.name),
    );
    if (answer == null) return;

    final String? error = await ref
        .read(assetActionsProvider.notifier)
        .returnAsset(
          orgId: orgId,
          asset: asset,
          nextStatus: answer['status']!,
          remark: answer['remark']!,
        );

    if (!context.mounted) return;
    _showMessage(context, error ?? 'Asset returned.');
  }

  Future<void> _changeStatus(
    BuildContext context,
    WidgetRef ref,
    Asset asset,
    String newStatus,
  ) async {
    // Retiring is a big step, so we ask first.
    if (newStatus == 'retired') {
      final bool ok = await _confirm(
        context,
        title: 'Retire asset?',
        message:
            '"${asset.name}" will no longer be used. '
            'You can mark it available again later.',
        button: 'Retire',
      );
      if (!ok || !context.mounted) return;
    }

    final String? error = await ref
        .read(assetActionsProvider.notifier)
        .setStatus(orgId: orgId, assetId: asset.id, status: newStatus);

    if (!context.mounted) return;
    _showMessage(context, error ?? 'Status updated.');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Asset asset) async {
    final bool ok = await _confirm(
      context,
      title: 'Delete asset?',
      message:
          '"${asset.name}" (${asset.assetCode}) will be deleted for good. '
          'This cannot be undone.',
      button: 'Delete',
    );
    if (!ok || !context.mounted) return;

    final String? error = await ref
        .read(assetActionsProvider.notifier)
        .delete(orgId: orgId, assetId: asset.id);
    if (!context.mounted) return;

    if (error != null) {
      _showMessage(context, error);
      return;
    }

    // Take the messenger first: this screen closes with pop().
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(); // back to the list
    messenger.showSnackBar(const SnackBar(content: Text('Asset deleted.')));
  }

  // ===================== Small helpers =====================

  // The people who can hold an asset: active employees and asset managers.
  // [skipUid] = the current holder (hidden when transferring).
  List<PersonRef> _people(List<OrgMember> members, String? skipUid) {
    final List<PersonRef> people = [];
    for (final m in members) {
      final bool canHold =
          m.role == Roles.employee || m.role == Roles.assetManager;
      if (m.isActive && canHold && m.id != skipUid) {
        people.add(
          PersonRef(uid: m.id, name: m.name, role: m.role, code: m.employeeId),
        );
      }
    }
    return people;
  }

  // "Aarav Sharma (EMP-0001) · Employee"
  String _personText(PersonRef p) {
    String text = p.name;
    if (p.code != null && p.code!.isNotEmpty) text += ' (${p.code})';
    return '$text · ${_roleLabel(p.role)}';
  }

  String _roleLabel(String role) {
    switch (role) {
      case Roles.orgAdmin:
        return 'Org Admin';
      case Roles.assetManager:
        return 'Asset Manager';
      case Roles.employee:
        return 'Employee';
      case Roles.superAdmin:
        return 'Super Admin';
      default:
        return role;
    }
  }

  // "Are you sure?" popup. Gives true when the big button was pressed.
  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String button,
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(button),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // A card with a title and some rows.
  Widget _card(BuildContext context, String title, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  // One line: grey label on the left, value on the right.
  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
