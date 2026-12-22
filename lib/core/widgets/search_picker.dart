import 'package:material_ui/material_ui.dart';

/// One choice in the picker.
class PickItem {
  const PickItem(this.id, this.name);
  final String id;
  final String name;
}

/// A field that looks like a dropdown. Tap it to pick from a list with search.
class SearchPickerField extends StatelessWidget {
  const SearchPickerField({
    super.key,
    required this.label,
    required this.valueText,
    required this.onTap,
  });

  final String label;
  final String valueText; // text shown now, e.g. "All Categories"
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(valueText, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Opens a bottom sheet with a search box and the [items].
/// Returns the chosen id, '' for "All", or null if the user closed it.
Future<String?> pickWithSearch(
  BuildContext context, {
  required String title,
  required String allLabel,
  required List<PickItem> items,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PickerSheet(title: title, allLabel: allLabel, items: items),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.allLabel,
    required this.items,
  });

  final String title;
  final String allLabel;
  final List<PickItem> items;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    // Keep only the items that contain the search text.
    final List<PickItem> shown = [];
    for (final item in widget.items) {
      if (item.name.toLowerCase().contains(_search.toLowerCase())) {
        shown.add(item);
      }
    }

    return Padding(
      // Move up when the keyboard opens.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search ${widget.title}',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
            ),
            ListTile(
              title: Text(widget.allLabel),
              onTap: () => Navigator.pop(context, ''),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final item in shown)
                    ListTile(
                      title: Text(item.name),
                      onTap: () => Navigator.pop(context, item.id),
                    ),
                  if (shown.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: Text('Nothing found.')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
