import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/asset_category.dart';
import '../../../data/models/attribute_def.dart';
import '../viewmodels/category_viewmodel.dart';

/// Editable copy of one attribute while the form is open.
class _AttrDraft {
  _AttrDraft({
    this.id,
    String labelText = '',
    this.dataType = 'text',
    this.required = false,
    String optionsText = '',
    this.active = true,
    this.isNew = true,
  })  : label = TextEditingController(text: labelText),
        options = TextEditingController(text: optionsText);

  factory _AttrDraft.from(AttributeDef a) => _AttrDraft(
        id: a.id,
        labelText: a.label,
        dataType: a.dataType,
        required: a.required,
        optionsText: a.options.join(', '),
        active: a.isActive,
        isNew: false,
      );

  final String? id; // null until the first save
  final TextEditingController label;
  final TextEditingController options;
  String dataType;
  bool required;
  bool active;
  final bool isNew;

  void dispose() {
    label.dispose();
    options.dispose();
  }
}

/// Add a category, or edit one when [category] is given.
class CategoryFormScreen extends ConsumerStatefulWidget {
  const CategoryFormScreen({super.key, this.category, this.orgId});

  final AssetCategory? category;

  /// NEW: null = global category (Super Admin).
  /// Set = category of this organization (Org Admin).
  final String? orgId;

  @override
  ConsumerState<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends ConsumerState<CategoryFormScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _typeInput = TextEditingController();
  final List<_AttrDraft> _attrs = [];
  final List<SuggestedType> _types = [];
  String? _error;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    if (c != null) {
      _name.text = c.name;
      _description.text = c.description ?? '';
      _attrs.addAll(c.attributes.map(_AttrDraft.from));
      _types.addAll(c.suggestedTypes);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _typeInput.dispose();
    for (final d in _attrs) {
      d.dispose();
    }
    super.dispose();
  }

  String _slug(String s) => s
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  void _addType() {
    final name = _typeInput.text.trim();
    if (name.isEmpty) return;
    final id = _slug(name);
    if (_types.any((t) => t.id == id)) {
      setState(() => _error = 'That asset type is already added.');
      return;
    }
    setState(() {
      _types.add(SuggestedType(id: id, name: name));
      _typeInput.clear();
      _error = null;
    });
  }

  void _addAttribute() {
    setState(() => _attrs.add(_AttrDraft()));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a category name.');
      return;
    }

    // NEW: compare with global categories and (for an Org Admin)
    // with the organization's own categories too.
    final globalList =
        ref.read(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final orgList = widget.orgId == null
        ? <AssetCategory>[]
        : (ref.read(orgCategoriesProvider(widget.orgId!)).asData?.value ??
            <AssetCategory>[]);
    final others = [...globalList, ...orgList];
    final duplicate = others.any((c) =>
        c.id != widget.category?.id &&
        c.name.trim().toLowerCase() == name.toLowerCase());
    if (duplicate) {
      setState(() => _error = 'A category with this name already exists.');
      return;
    }

    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final attributes = <AttributeDef>[];
    final seen = <String>{};
    for (var i = 0; i < _attrs.length; i++) {
      final d = _attrs[i];
      final label = d.label.text.trim();
      if (label.isEmpty) {
        setState(() => _error = 'Every attribute needs a name.');
        return;
      }
      if (!seen.add(label.toLowerCase())) {
        setState(() => _error = 'Duplicate attribute: $label');
        return;
      }
      final options = d.dataType == 'dropdown'
          ? d.options.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : <String>[];
      if (d.dataType == 'dropdown' && options.isEmpty) {
        setState(() => _error = 'Add options for "$label" (comma separated).');
        return;
      }
      attributes.add(AttributeDef(
        id: d.id ?? 'attr_${stamp}_$i',
        label: label,
        dataType: d.dataType,
        required: d.required,
        options: options,
        status: d.active ? 'active' : 'inactive',
      ));
    }

    setState(() => _error = null);
    final error = await ref.read(categoryActionsProvider.notifier).save(
          id: widget.category?.id,
          orgId: widget.orgId, // NEW
          name: name,
          description: _description.text.trim(),
          attributes: attributes,
          suggestedTypes: List.of(_types),
        );

    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_isEdit ? 'Category updated' : 'Category added')),
    );
    Navigator.of(context).pop();
  }

  Widget _attributeCard(int index, _AttrDraft d) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: d.active ? 1 : 0.5,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: d.label,
                      decoration:
                          const InputDecoration(labelText: 'Attribute name'),
                    ),
                  ),
                  IconButton(
                    tooltip: d.isNew
                        ? 'Remove'
                        : (d.active ? 'Deactivate' : 'Reactivate'),
                    icon: Icon(d.isNew
                        ? Icons.delete_outline
                        : (d.active
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined)),
                    onPressed: () => setState(() {
                      if (d.isNew) {
                        _attrs.removeAt(index);
                        d.dispose();
                      } else {
                        d.active = !d.active;
                      }
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: d.dataType,
                decoration: const InputDecoration(labelText: 'Field type'),
                items: AttributeDef.dataTypes.entries
                    .map((e) =>
                        DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setState(() => d.dataType = v ?? 'text'),
              ),
              if (d.dataType == 'dropdown') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: d.options,
                  decoration: const InputDecoration(
                    labelText: 'Options (comma separated)',
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Required'),
                value: d.required,
                onChanged: (v) => setState(() => d.required = v),
              ),
              if (!d.active)
                Text('Inactive: hidden from new asset forms',
                    style: TextStyle(color: scheme.outline, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(categoryActionsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit category' : 'Add category')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Category name *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 24),
          Text('Default attributes',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_attrs.isEmpty) const Text('No attributes yet.'),
          for (var i = 0; i < _attrs.length; i++) _attributeCard(i, _attrs[i]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addAttribute,
              icon: const Icon(Icons.add),
              label: const Text('Add attribute'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Suggested asset types',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in _types)
                InputChip(
                  label: Text(t.name),
                  onDeleted: () => setState(() => _types.remove(t)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _typeInput,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'New asset type'),
                  onSubmitted: (_) => _addType(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _addType,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_error!,
                  style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: saving ? null : _save,
            child: saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_isEdit ? 'Save changes' : 'Add category'),
          ),
        ],
      ),
    );
  }
}
