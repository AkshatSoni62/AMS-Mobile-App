import 'package:material_ui/material_ui.dart';

/// Small popup that asks for an asset type name.
/// It sends the typed name back when you press "Add".
class TypeNameDialog extends StatefulWidget {
  const TypeNameDialog({super.key});

  @override
  State<TypeNameDialog> createState() => _TypeNameDialogState();
}

class _TypeNameDialogState extends State<TypeNameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _name.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text); // send the name back
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add asset type'),
      content: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Type name (e.g. Monitor)'),
        onSubmitted: (_) => _submit(),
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