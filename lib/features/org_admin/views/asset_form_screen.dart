import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/cloudinary_service.dart';
import '../../../core/constants.dart';
import '../../../data/models/asset.dart';
import '../../../data/models/asset_category.dart';
import '../../../data/models/asset_type.dart';
import '../../../data/models/attribute_def.dart';
import '../../../data/models/org_member.dart';
import '../../../data/models/person_ref.dart';
import '../../super_admin/viewmodels/category_viewmodel.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/asset_type_viewmodel.dart';
import '../viewmodels/asset_viewmodel.dart';
import '../viewmodels/member_viewmodel.dart';
import 'type_attributes_screen.dart';
import 'type_name_dialog.dart';

/// "Add asset" form. The same screen is used by Org Admin and Asset Manager.
/// When [asset] is given, the form is in EDIT mode (it shows that asset).
/// Steps on the screen:
///   1. choose a category and a type
///   2. name, location, "general asset" switch
///   3. more details (fields made from the category + type, and you can
///      add a new one)
///   4. optionally assign to a person
class AssetFormScreen extends ConsumerStatefulWidget {
  const AssetFormScreen({super.key, required this.orgId, this.asset});

  final String orgId;
  final Asset? asset; // null = add a new asset, set = edit this asset

  @override
  ConsumerState<AssetFormScreen> createState() => _AssetFormScreenState();
}

class _AssetFormScreenState extends ConsumerState<AssetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _imagePicker = ImagePicker();
  final _cloudinary = CloudinaryService();

  XFile? _pickedImage;
  Uint8List? _pickedImageBytes;
  String? _existingImageUrl;
  bool _uploadingImage = false;

  String? _categoryId; // chosen category
  String? _typeId; // chosen type
  bool _isGeneral = false; // true = cannot be assigned
  String? _assigneeId; // chosen person (member id). null = do not assign
  String? _error;

  bool get _isEdit => widget.asset != null;

  // Values typed so far (attribute id -> text). When the type or category
  // changes, a new field with the SAME attribute id gets its old value back.
  final Map<String, String> _oldValues = {};
  // Values of inactive attributes: not shown, but kept when saving.
  Map<String, dynamic> _hiddenValues = {};

  // The attribute fields for the chosen category + type.
  List<AttributeDef> _attributes = [];
  // One text box controller per attribute (for text and number fields).
  final Map<String, TextEditingController> _controllers = {};
  // The chosen option per dropdown attribute.
  final Map<String, String?> _dropdownValues = {};

  @override
  void initState() {
    super.initState();
    final asset = widget.asset;
    if (asset == null) return; // "Add asset": nothing to fill in

    // Edit mode: fill the form with the saved asset.
    _name.text = asset.name;
    _location.text = asset.location ?? '';
    _isGeneral = asset.isGeneral;
    _categoryId = asset.categoryId;
    _typeId = asset.typeId;
    _existingImageUrl = asset.imageUrl;
    for (final entry in asset.values.entries) {
      _oldValues[entry.key] = entry.value.toString();
    }

    // Find the saved category and type, to make the attribute fields.
    final globalCats =
        ref.read(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final orgCats =
        ref.read(orgCategoriesProvider(widget.orgId)).asData?.value ??
        <AssetCategory>[];
    AssetCategory? category;
    for (final c in [...globalCats, ...orgCats]) {
      if (c.id == asset.categoryId) category = c;
    }
    final types =
        ref.read(orgAssetTypesProvider(widget.orgId)).asData?.value ??
        <AssetType>[];
    AssetType? type;
    for (final t in types) {
      if (t.id == asset.typeId) type = t;
    }
    _hiddenValues = _hiddenValuesFor(type, category);
    _buildAttributeFields(_attributesFor(type, category));
  }

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _clearAttributeFields();
    super.dispose();
  }

  // Throws away the old attribute fields.
  void _clearAttributeFields() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _dropdownValues.clear();
    _attributes = [];
  }

  // Makes new attribute fields from a list of attributes.
  // Fields whose attribute id was used before get their old value back.
  void _buildAttributeFields(List<AttributeDef> attributes) {
    _rememberValues();
    _clearAttributeFields();
    _attributes = attributes;
    for (final a in attributes) {
      final String? old = _oldValues[a.id];
      if (a.dataType == 'dropdown') {
        // keep the old choice only if it is still one of the options
        _dropdownValues[a.id] = a.options.contains(old) ? old : null;
      } else {
        _controllers[a.id] = TextEditingController(text: old ?? '');
      }
    }
  }

  // Saves what is typed in the fields now, before they are thrown away.
  void _rememberValues() {
    for (final entry in _controllers.entries) {
      final text = entry.value.text.trim();
      if (text.isEmpty) {
        _oldValues.remove(entry.key);
      } else {
        _oldValues[entry.key] = text;
      }
    }
    for (final entry in _dropdownValues.entries) {
      if (entry.value == null) {
        _oldValues.remove(entry.key);
      } else {
        _oldValues[entry.key] = entry.value!;
      }
    }
  }

  // The ACTIVE attributes of a category + type (the fields we show).
  List<AttributeDef> _attributesFor(AssetType? type, AssetCategory? category) {
    final List<AttributeDef> list = [];
    if (type == null || category == null) return list;
    for (final a in category.attributes) {
      if (a.isActive) list.add(a);
    }
    for (final a in type.customAttributes) {
      if (a.isActive) list.add(a);
    }
    return list;
  }

  // Saved values of INACTIVE attributes (we do not show them, but keep them).
  Map<String, dynamic> _hiddenValuesFor(
    AssetType? type,
    AssetCategory? category,
  ) {
    final Map<String, dynamic> hidden = {};
    final asset = widget.asset;
    if (asset == null || type == null || category == null) return hidden;
    for (final a in [...category.attributes, ...type.customAttributes]) {
      if (!a.isActive && asset.values.containsKey(a.id)) {
        hidden[a.id] = asset.values[a.id];
      }
    }
    return hidden;
  }

  // Called when the category dropdown changes.
  void _onCategoryChanged(String? categoryId) {
    setState(() {
      _categoryId = categoryId;
      _typeId = null; // the old type no longer fits
      _hiddenValues = {};
      _buildAttributeFields([]);
    });
  }

  // Called when the type dropdown changes.
  // Attribute fields = the category's default attributes + the type's custom ones.
  void _onTypeChanged(AssetType? type, AssetCategory? category) {
    setState(() {
      _typeId = type?.id;
      _hiddenValues = _hiddenValuesFor(type, category);
      _buildAttributeFields(_attributesFor(type, category));
    });
  }

  // "Add more details": the field is missing, so we add it to this asset
  // type (same popup and same saving as in the Categories tab).
  // The new field shows up here at once and is also there for the next assets.
  Future<void> _addDetail(AssetType type, AssetCategory category) async {
    final AttributeDef? newAttr = await showDialog<AttributeDef>(
      context: context,
      builder: (_) => const AttributeDialog(),
    );
    if (newAttr == null || !mounted) return;

    // The name must not repeat a default or custom detail.
    final allLabels = [
      ...category.attributes.map((a) => a.label.toLowerCase()),
      ...type.customAttributes.map((a) => a.label.toLowerCase()),
    ];
    if (allLabels.contains(newAttr.label.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${newAttr.label}" already exists.')),
      );
      return;
    }

    // Who added it? (shown as "Added by ...")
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
    final newList = [...type.customAttributes, attrWithCreator];

    final String? error = await ref
        .read(assetTypeActionsProvider.notifier)
        .saveAttributes(orgId: widget.orgId, typeId: type.id, attributes: newList);
    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    // Show the new field now (what is typed in the other fields stays).
    _onTypeChanged(
      AssetType(
        id: type.id,
        categoryId: type.categoryId,
        name: type.name,
        customAttributes: newList,
        status: type.status,
        createdBy: type.createdBy,
      ),
      category,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${newAttr.label}" added.')),
    );
  }

  Future<void> _addType(
      AssetCategory category,
      List<AssetType> allTypes,
      ) async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (_) => const TypeNameDialog(),
    );
    if (name == null || !mounted) return;

    final cleanName = name.trim();
    AssetType? existingType;
    for (final type in allTypes) {
      if (type.categoryId == category.id &&
          type.name.toLowerCase() == cleanName.toLowerCase()) {
        existingType = type;
        break;
      }
    }

    if (existingType != null) {
      if (existingType.isActive) {
        _onTypeChanged(existingType, category);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That type already exists.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'That type is inactive. Reactivate it from the Categories tab.',
            ),
          ),
        );
      }
      return;
    }

    // Make the id first, so we can select the new type right after saving.
    final actions = ref.read(assetTypeActionsProvider.notifier);
    final String typeId = actions.newTypeId(widget.orgId);

    // addType returns the error message, or null when it worked.
    final String? error = await actions.addType(
      orgId: widget.orgId,
      typeId: typeId,
      categoryId: category.id,
      name: cleanName,
    );
    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    _onTypeChanged(
      AssetType(
        id: typeId,
        categoryId: category.id,
        name: cleanName,
        customAttributes: const [],
        status: 'active',
      ),
      category,
    );
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('"$cleanName" added.')));
  }

  Future<void> _save(List<OrgMember> assignableMembers) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return; // shows the red messages

    // Collect the attribute values: attribute id -> value.
    final Map<String, dynamic> values = {};
    for (final a in _attributes) {
      if (a.dataType == 'dropdown') {
        final chosen = _dropdownValues[a.id];
        if (chosen != null) values[a.id] = chosen;
      } else {
        final text = _controllers[a.id]!.text.trim();
        if (text.isEmpty) continue; // optional and left empty
        values[a.id] = a.dataType == 'number' ? num.parse(text) : text;
      }
    }
    values.addAll(_hiddenValues); // values of inactive attributes stay

    // Who gets the asset? (nobody for a general asset)
    PersonRef? assignee;
    if (!_isGeneral && _assigneeId != null) {
      for (final m in assignableMembers) {
        if (m.id == _assigneeId) {
          assignee = PersonRef(
            uid: m.id,
            name: m.name,
            role: m.role,
            code: m.employeeId,
          );
        }
      }
    }

    String? imageUrl = _existingImageUrl;
    if (_pickedImage != null) {
      setState(() {
        _error = null;
        _uploadingImage = true;
      });
      try {
        imageUrl = await _cloudinary.uploadImage(
          _pickedImage!,
          folder: 'ams_assets/${widget.orgId}',
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _uploadingImage = false;
          _error = 'Could not upload image: $e';
        });
        return;
      }
      if (!mounted) return;
      setState(() => _uploadingImage = false);
    }

    final actions = ref.read(assetActionsProvider.notifier);
    String? error; // the error message, or null when it worked
    if (_isEdit) {
      error = await actions.updateDetails(
        orgId: widget.orgId,
        assetId: widget.asset!.id,
        name: _name.text.trim(),
        categoryId: _categoryId!,
        typeId: _typeId!,
        values: values,
        isGeneral: _isGeneral,
        location: _location.text.trim(),
        imageUrl: imageUrl,
      );
    } else {
      error = await actions.register(
        orgId: widget.orgId,
        name: _name.text.trim(),
        categoryId: _categoryId!,
        typeId: _typeId!,
        values: values,
        isGeneral: _isGeneral,
        location: _location.text.trim(),
        imageUrl: imageUrl,
        assignedTo: assignee,
      );
    }

    if (!mounted) return;

    if (error != null) {
      setState(() => _error = error);
      return;
    }

    Navigator.of(context).pop(); // back to the list / details
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_isEdit ? 'Asset updated' : 'Asset added')),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedImage = file;
        _pickedImageBytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not pick image.')),
      );
    }
  }

  Widget _imagePickerSection() {
    final hasLocal = _pickedImageBytes != null;
    final hasRemote =
        !hasLocal && _existingImageUrl != null && _existingImageUrl!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Asset photo (optional)',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        if (hasLocal || hasRemote) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: hasLocal
                  ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                  : Image.network(_existingImageUrl!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(hasLocal || hasRemote ? 'Change photo' : 'Gallery'),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Camera'),
            ),
            if (hasLocal)
              TextButton.icon(
                onPressed: () => setState(() {
                  _pickedImage = null;
                  _pickedImageBytes = null;
                }),
                icon: const Icon(Icons.close),
                label: const Text('Remove'),
              ),
          ],
        ),
      ],
    );
  }

  // One attribute field: a dropdown, a number box or a text box.
  Widget _attributeField(AttributeDef a) {
    final label = a.required ? '${a.label} *' : a.label;

    if (a.dataType == 'dropdown') {
      return DropdownButtonFormField<String>(
        initialValue: _dropdownValues[a.id],
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: a.options
            .map((o) => DropdownMenuItem<String>(value: o, child: Text(o)))
            .toList(),
        onChanged: (value) => setState(() => _dropdownValues[a.id] = value),
        validator: (value) => (a.required && value == null) ? 'Required' : null,
      );
    }

    return TextFormField(
      controller: _controllers[a.id],
      keyboardType: a.dataType == 'number'
          ? TextInputType.number
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        helperText: a.dataType == 'dateDuration'
            ? 'e.g. 3 years, or a date'
            : null,
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return a.required ? 'Required' : null;
        if (a.dataType == 'number' && num.tryParse(text) == null) {
          return 'Enter a number';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(assetActionsProvider);
    final addingType = ref.watch(assetTypeActionsProvider);

    // ---- Data for the dropdowns ----
    // Categories: global ones + this organization's own (active only).
    final globalCats =
        ref.watch(categoriesProvider).asData?.value ?? <AssetCategory>[];
    final orgCats =
        ref.watch(orgCategoriesProvider(widget.orgId)).asData?.value ??
            <AssetCategory>[];
    final categories = [
      ...globalCats,
      ...orgCats,
    ].where((c) => c.isActive).toList();

    // Types of the chosen category (active only).
    final typesAsync = ref.watch(orgAssetTypesProvider(widget.orgId));
    final allTypes = typesAsync.asData?.value ?? <AssetType>[];
    final typesHere = allTypes
        .where((t) => t.categoryId == _categoryId && t.isActive)
        .toList();

    // People who can receive an asset: active employees and asset managers.
    final allMembers =
        ref.watch(orgMembersProvider(widget.orgId)).asData?.value ??
            <OrgMember>[];
    final assignable = allMembers
        .where(
          (m) =>
      m.isActive &&
          (m.role == Roles.employee || m.role == Roles.assetManager),
    )
        .toList();

    // A dropdown must never hold a value that is not in its list.
    final String? categoryValue = categories.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;
    AssetCategory? selectedCategory;
    for (final category in categories) {
      if (category.id == categoryValue) selectedCategory = category;
    }
    final String? typeValue = typesHere.any((t) => t.id == _typeId)
        ? _typeId
        : null;
    AssetType? selectedType;
    for (final t in typesHere) {
      if (t.id == typeValue) selectedType = t;
    }
    final String? assigneeValue = assignable.any((m) => m.id == _assigneeId)
        ? _assigneeId
        : null;

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit asset' : 'Add asset')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---------- 1. Category and type ----------
              Text(
                '1. Category and type',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: categoryValue,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category *'),
                items: categories
                    .map(
                      (c) => DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                    .toList(),
                onChanged: _onCategoryChanged,
                validator: (value) =>
                value == null ? 'Choose a category' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('$categoryValue:$typeValue'),
                initialValue: typeValue,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Asset type *'),
                items: typesHere
                    .map(
                      (t) => DropdownMenuItem<String>(
                    value: t.id,
                    child: Text(t.name),
                  ),
                )
                    .toList(),
                onChanged: categoryValue == null
                    ? null
                    : (value) {
                  // find the chosen type and category objects
                  AssetType? chosenType;
                  for (final t in typesHere) {
                    if (t.id == value) chosenType = t;
                  }
                  AssetCategory? chosenCategory;
                  for (final c in categories) {
                    if (c.id == categoryValue) chosenCategory = c;
                  }
                  _onTypeChanged(chosenType, chosenCategory);
                },
                validator: (value) => value == null ? 'Choose a type' : null,
              ),
              if (selectedCategory != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed:
                    !typesAsync.hasValue ||
                        typesAsync.hasError ||
                        addingType
                        ? null
                        : () => _addType(selectedCategory!, allTypes),
                    icon: const Icon(Icons.add),
                    label: const Text('Add type'),
                  ),
                ),
              if (categoryValue != null && typesAsync.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Could not load types.\n${typesAsync.error}'),
                )
              else if (categoryValue != null && !typesAsync.hasValue)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Loading types...'),
                )
              else if (categoryValue != null && typesHere.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'No types in this category yet. Tap "Add type" to create one.',
                    ),
                  ),
              const SizedBox(height: 24),

              // ---------- 2. Details ----------
              Text(
                '2. Details',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Asset name *'),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Enter a name for this asset'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _location,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Location (optional)',
                  helperText: 'e.g. Pantry, Floor 2',
                ),
              ),
              const SizedBox(height: 16),
              _imagePickerSection(),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('General asset'),
                subtitle: const Text(
                  'Cannot be assigned to a person (e.g. AC, fan, kitchen items)',
                ),
                value: _isGeneral,
                onChanged: (value) {
                  // An assigned asset can't become a general asset.
                  if (value && widget.asset?.assignedTo != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'This asset is assigned. Return it first, '
                          'then mark it as a general asset.',
                        ),
                      ),
                    );
                    return;
                  }
                  setState(() {
                    _isGeneral = value;
                    if (value) {
                      _assigneeId = null; // general assets are never assigned
                    }
                  });
                },
              ),

              // ---------- 3. More details (fields) ----------
              if (selectedType != null && selectedCategory != null) ...[
                const SizedBox(height: 16),
                Text(
                  '3. More details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                for (final a in _attributes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _attributeField(a),
                  ),
                // A needed field is missing? Add it here.
                OutlinedButton.icon(
                  onPressed: addingType
                      ? null
                      : () => _addDetail(selectedType!, selectedCategory!),
                  icon: const Icon(Icons.add),
                  label: const Text('Add more details'),
                ),
              ],

              // ---------- 4. Assign (only when adding) ----------
              if (!_isEdit) ...[
              const SizedBox(height: 16),
              Text(
                '4. Assign (optional)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: assigneeValue,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Assign to',
                  helperText: _isGeneral
                      ? "General assets can't be assigned"
                      : null,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text("Don't assign now"),
                  ),
                  for (final m in assignable)
                    DropdownMenuItem<String?>(
                      value: m.id,
                      child: Text(
                        '${m.name} (${m.employeeId})'
                            '${m.role == Roles.assetManager ? ' · Manager' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                // null disables the dropdown when the asset is a general asset
                onChanged: _isGeneral
                    ? null
                    : (value) => setState(() => _assigneeId = value),
              ),
              ],

              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_error!),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed:
                    (saving || _uploadingImage) ? null : () => _save(assignable),
                child: (saving || _uploadingImage)
                    ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : Text(_isEdit ? 'Save changes' : 'Add asset'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}