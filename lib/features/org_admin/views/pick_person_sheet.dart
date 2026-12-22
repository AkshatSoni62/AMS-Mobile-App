import 'package:material_ui/material_ui.dart';

import '../../../core/constants.dart';
import '../../../data/models/person_ref.dart';

/// Bottom sheet with a list of people. Gives back the person that was tapped,
/// or null if the sheet is closed. Used by "Assign" and "Transfer".
Future<PersonRef?> pickPerson(BuildContext context, List<PersonRef> people) {
  return showModalBottomSheet<PersonRef>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      if (people.isEmpty) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Text('No active employees or asset managers to choose from.'),
        );
      }

      return ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Choose a person',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          for (final p in people)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(p.name),
              subtitle: Text(
                '${p.code ?? ''}'
                '${p.role == Roles.assetManager ? ' · Manager' : ''}',
              ),
              onTap: () => Navigator.pop(sheetContext, p),
            ),
        ],
      );
    },
  );
}
