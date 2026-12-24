/*
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Popup for "Return asset": choose the status after return + a remark.
/// Gives back {'status': ..., 'remark': ...}, or null if cancelled.
class IssueRemarks extends StatefulWidget {
  const IssueRemarks({super.key, required this.holderName});

  final String holderName;

  @override
  State<IssueRemarks> createState() => _IssueRemarks();
}

class _IssueRemarks extends State<IssueRemarks> {
final _remark = TextEditingController();
String _status = 'awaitingInspection'; // awaitingInspection | resolved | inProgress

@override
void dispose() {
_remark.dispose();
super.dispose();
}

  @override
  Widget build(BuildContext context , WidgetRef ref) {
    return AlertDialog(
  title : const Text('Issue description'),
  content: SingleChildScrollView(
    child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(''),
    const SizedBox(height: 16),
    DropdownButtonFormField<String>(
      initialValue: _status,
      isExpanded: true,
      decoration: const InputDecoration(
      labelText: 'Status after this',
),
    items: const [
      DropdownMenuItem(value: 'inProgress', child: Text('inProgress')),
      DropdownMenuItem(value: 'underMaintenance', child: Text('Under maintenance')),
      DropdownMenuItem(value: 'resolved', child: Text('Resolved'),
),
],
onChanged: (value) => setState(() => _status = value!),
)

],

),
),
actions: [
        TextButton(
        onPressed: () => Navigator.pop(context),
    child: const Text('Cancel'),
    ),
FilledButton(
onPressed: () => Navigator.pop(context,
  {
  'status' : _status,
  'remark' : _remark.text.trim(),
  }),
    child: const Text('Set Status'),
    ),
],

);
}
}
*/
