import 'package:material_ui/material_ui.dart';

/// Popup for "Return asset": choose the status after return + a remark.
/// Gives back {'status': ..., 'remark': ...}, or null if cancelled.
class ReturnAssetDialog extends StatefulWidget {
  const ReturnAssetDialog({super.key, required this.holderName});

  final String holderName;

  @override
  State<ReturnAssetDialog> createState() => _ReturnAssetDialogState();
}

class _ReturnAssetDialogState extends State<ReturnAssetDialog> {
  final _remark = TextEditingController();
  String _status = 'available'; // available | underMaintenance

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Return asset'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Take the asset back from ${widget.holderName}.'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Status after return',
              ),
              items: const [
                DropdownMenuItem(value: 'available', child: Text('Available')),
                DropdownMenuItem(
                  value: 'underMaintenance',
                  child: Text('Under maintenance'),
                ),
              ],
              onChanged: (value) => setState(() => _status = value!),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _remark,
              decoration: const InputDecoration(
                labelText: 'Remark (optional)',
                hintText: 'e.g. Screen scratched',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'status': _status,
            'remark': _remark.text.trim(),
          }),
          child: const Text('Return'),
        ),
      ],
    );
  }
}
