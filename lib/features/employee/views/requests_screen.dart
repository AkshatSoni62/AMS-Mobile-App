import 'package:material_ui/material_ui.dart';

import 'available_assets_list.dart';
import 'return_assets_list.dart';

/// Employee "Requests" tab: two parts, switched at the top.
///  - Request New Asset: the available assets of my organization
///  - Return Request: give one of my assets back
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  String _part = 'new'; // new | return

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'new', label: Text('Request New Asset')),
              ButtonSegment(value: 'return', label: Text('Return Request')),
            ],
            selected: {_part},
            onSelectionChanged: (s) => setState(() => _part = s.first),
          ),
        ),
        Expanded(
          child: _part == 'new'
              ? const AvailableAssetsList()
              : const ReturnAssetsList(),
        ),
      ],
    );
  }
}
