import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../../data/models/person_ref.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/asset_type_viewmodel.dart';

/// Details (fields) of ONE asset type:
///  - Default attributes (from the category): read only
///  - Custom attributes (this organization's own): add, activate / deactivate
class TypeAttributesScreen extends ConsumerWidget {
  const TypeAttributesScreen({
    super.key,
    required this.orgId,
    required this.category,
    required this.typeId,
  });

  final String orgId;
  final AssetCategory category;
  final String typeId;

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Finds our type in the live list.
  AssetType? _findType(List<AssetType> types) {
    for (final t in types) {
      if (t.id == typeId) return t;
    }
    return null;
  }

  // Opens the popup, then saves the list with the new attribute added.
  Future<void> _addAttribute(
    BuildContext context,
    WidgetRef ref,
    AssetType type,
  ) async {
    final AttributeDef? newAttr = await showDialog<AttributeDef>(
      context: context,
      builder: (_) => const AttributeDialog(),
    );
    if (newAttr == null || !context.mounted) return;

    // The name must not repeat a default or custom attribute.
    final allLabels = [
      ...category.attributes.map((a) => a.label.toLowerCase()),
      ...type.customAttributes.map((a) => a.label.toLowerCase()),
    ];
    if (allLabels.contains(newAttr.label.toLowerCase())) {
      _showMessage(context, '"${newAttr.label}" already exists.');
      return;
    }

    // Who added it? (shown later as "Added by ...")
    final session = ref.read(authViewModelProvider).session;
    final attrWithCreator = AttributeDef(
      id: newAttr.id,
      label: newAttr.label,
      dataType: newAttr.dataType,
      required: newAttr.required,
      options: newAttr.options,
      status: 'active',
      createdBy: session == null
          ? null
          : PersonRef(uid: session.uid, name: session.name, role: session.role),
    );

    final String? error = await ref.read(assetTypeActionsProvider.notifier).saveAttributes(
          orgId: orgId,
          typeId: type.id,
          attributes: [...type.customAttributes, attrWithCreator],
        );

    if (!context.mounted) return;
    _showMessage(context, error ?? '"${newAttr.label}" added.');
  }

  // Switches one attribute between active and inactive.
  Future<void> _toggleAttribute(
    BuildContext context,
    WidgetRef ref,
    AssetType type,
    AttributeDef attr,
  ) async {
    final List<AttributeDef> updated = [];
    for (final a in type.customAttributes) {
      if (a.id == attr.id) {
        updated.add(AttributeDef(
          id: a.id,
          label: a.label,
          dataType: a.dataType,
          required: a.required,
          options: a.options,
          status: a.isActive ? 'inactive' : 'active',
          createdBy: a.createdBy,
        ));
      } else {
        updated.add(a);
      }
    }

    final String? error = await ref.read(assetTypeActionsProvider.notifier).saveAttributes(
          orgId: orgId,
          typeId: type.id,
          attributes: updated,
        );
    if (error != null && context.mounted) {
      _showMessage(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = ref.watch(orgAssetTypesProvider(orgId)).asData?.value ?? <AssetType>[];
    final type = _findType(types);

    if (type == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(type.name)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addAttribute(context, ref, type),
        icon: const Icon(Icons.add),
        label: const Text('Add more details'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // ---------- Default attributes (read only) ----------
          Text('Default details (from ${category.name})',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (category.attributes.isEmpty) const Text('None'),
          for (final a in category.attributes.where((a) => a.isActive))
            Card(
              child: ListTile(
                title: Text(a.label),
                subtitle: Text('${a.dataTypeLabel} · ${a.required ? 'Required' : 'Optional'}'),
                trailing: const Chip(label: Text('Default')),
              ),
            ),
          const SizedBox(height: 24),

          // ---------- Custom attributes ----------
          Text('More details (our organization)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (type.customAttributes.isEmpty)
            const Text('None yet. Tap "Add more details", e.g. Refresh Rate.'),
          for (final a in type.customAttributes)
            Card(
              child: ListTile(
                title: Text(a.label),
                subtitle: Text(
                  '${a.dataTypeLabel} · ${a.required ? 'Required' : 'Optional'}'
                  '${a.isActive ? '' : ' · Inactive'}'
                  '${a.createdBy == null ? '' : '\nAdded by ${a.createdBy!.name}'}',
                ),
                isThreeLine: a.createdBy != null,
                trailing: IconButton(
                  tooltip: a.isActive ? 'Deactivate' : 'Reactivate',
                  icon: Icon(a.isActive
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () => _toggleAttribute(context, ref, type, a),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Popup to create one custom attribute. Sends the new attribute back.
class AttributeDialog extends StatefulWidget {
  const AttributeDialog({super.key});

  @override
  State<AttributeDialog> createState() => _AttributeDialogState();
}

class _AttributeDialogState extends State<AttributeDialog> {
  final _name = TextEditingController();
  final _options = TextEditingController();
  String _dataType = 'text';
  bool _required = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _options.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _name.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }

    // For a dropdown we need the choices, separated by commas.
    List<String> options = [];
    if (_dataType == 'dropdown') {
      options = _options.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (options.isEmpty) {
        setState(() => _error = 'Add the options, separated by commas.');
        return;
      }
    }

    final attr = AttributeDef(
      // a unique id that never changes, even if the name is edited later
      id: 'attr_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      label: label,
      dataType: _dataType,
      required: _required,
      options: options,
    );
    Navigator.of(context).pop(attr); // send it back
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add more details'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name (e.g. Refresh Rate)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _dataType,
              decoration: const InputDecoration(labelText: 'Field type'),
              items: AttributeDef.dataTypes.entries
                  .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                  .toList(),
              onChanged: (value) => setState(() => _dataType = value ?? 'text'),
            ),
            if (_dataType == 'dropdown') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _options,
                decoration: const InputDecoration(
                  labelText: 'Options (comma separated)',
                ),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Required'),
              value: _required,
              onChanged: (value) => setState(() => _required = value),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
