import 'package:material_ui/material_ui.dart';

/// Small green "Active" / grey "Inactive" label.
/// Reused on many screens.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    // green when active, grey when inactive
    final MaterialColor color = active ? Colors.green : Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12), // light background
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? 'Active' : 'Inactive',
        style: TextStyle(color: color.shade700, fontSize: 12),
      ),
    );
  }
}
