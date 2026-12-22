import 'package:material_ui/material_ui.dart';

/// Small coloured label for an asset status.
class AssetStatusPill extends StatelessWidget {
  const AssetStatusPill({super.key, required this.status});

  final String status; // available | allocated | underMaintenance | retired

  @override
  Widget build(BuildContext context) {
    String label;
    MaterialColor color;

    switch (status) {
      case 'available':
        label = 'Available';
        color = Colors.green;
        break;
      case 'allocated':
        label = 'Assigned';
        color = Colors.blue;
        break;
      case 'underMaintenance':
        label = 'Under maintenance';
        color = Colors.orange;
        break;
      case 'retired':
        label = 'Retired';
        color = Colors.grey;
        break;
      default:
        label = status;
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(color: color.shade700, fontSize: 12)),
    );
  }
}
