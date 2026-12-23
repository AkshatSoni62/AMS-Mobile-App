import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/cloudinary_service.dart';
import '../../../data/models/asset.dart';
import '../../org_admin/viewmodels/issue_viewmodel.dart';

/// The small form that opens under an asset card: category, description,
/// (image later) and Submit.
class IssueReportForm extends ConsumerStatefulWidget {
  const IssueReportForm({
    super.key,
    required this.orgId,
    required this.orgName,
    required this.asset,
    required this.onDone,
  });

  final String orgId;
  final String orgName;
  final Asset asset;
  final VoidCallback onDone; // called after the issue is saved

  @override
  ConsumerState<IssueReportForm> createState() => _IssueReportFormState();
}

class _IssueReportFormState extends ConsumerState<IssueReportForm> {
  final _description = TextEditingController();
  final _imagePicker = ImagePicker();
  final _cloudinary = CloudinaryService();
  String? _category; // null = nothing chosen yet
  XFile? _pickedImage;
  Uint8List? _pickedImageBytes;
  bool _uploadingImage = false;
  String? _error;

  static const _categories = {
    'hardware': 'Hardware problem',
    'software': 'Software problem',
    'physicalDamage': 'Physical damage',
    'notWorking': 'Not working',
    'other': 'Other',
  };

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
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

  Future<void> _submit() async {
    if (_category == null) {
      setState(() => _error = 'Please select a category.');
      return;
    }
    if (_description.text.trim().isEmpty) {
      setState(() => _error = 'Please describe the issue.');
      return;
    }

    String? imageUrl;
    if (_pickedImage != null) {
      setState(() {
        _error = null;
        _uploadingImage = true;
      });
      try {
        imageUrl = await _cloudinary.uploadImage(
          _pickedImage!,
          folder: 'ams_issues/${widget.orgId}',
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

    final String? error = await ref
        .read(issueActionsProvider.notifier)
        .report(
          orgId: widget.orgId,
          asset: widget.asset,
          issueCategory: _category!,
          description: _description.text.trim(),
          imageUrl: imageUrl,
        );
    if (!mounted) return;

    if (error != null) {
      setState(() => _error = error);
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Issue reported.')));
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final bool saving = ref.watch(issueActionsProvider);

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Reporting an issue for',
            style: TextStyle(color: Colors.grey),
          ),
          Text(
            '${widget.asset.name} · ${widget.asset.assetCode}\n'
            '${widget.orgName}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Issue Category',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Select a category'),
            items: [
              for (final e in _categories.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _description,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Issue Description',
              hintText: 'Describe the issue clearly...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          if (_pickedImageBytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.memory(_pickedImageBytes!, fit: BoxFit.cover),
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
                label: Text(_pickedImageBytes != null ? 'Change photo' : 'Gallery'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Camera'),
              ),
              if (_pickedImageBytes != null)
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
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: (saving || _uploadingImage) ? null : _submit,
            child: Text(
              _uploadingImage
                  ? 'Uploading image...'
                  : (saving ? 'Sending...' : 'Submit Issue'),
            ),
          ),
        ],
      ),
    );
  }
}
