import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  String? _category; // null = nothing chosen yet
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

  Future<void> _submit() async {
    if (_category == null) {
      setState(() => _error = 'Please select a category.');
      return;
    }
    if (_description.text.trim().isEmpty) {
      setState(() => _error = 'Please describe the issue.');
      return;
    }

    final String? error = await ref
        .read(issueActionsProvider.notifier)
        .report(
          orgId: widget.orgId,
          asset: widget.asset,
          issueCategory: _category!,
          description: _description.text.trim(),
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
            value: _category,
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
          // Image upload will use Cloudinary later (disabled for now).
          OutlinedButton.icon(
            onPressed: null,
            icon: Icon(Icons.image_outlined),
            label: Text('Upload Image (coming soon)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: saving ? null : _submit,
            child: Text(saving ? 'Sending...' : 'Submit Issue'),
          ),
        ],
      ),
    );
  }
}
