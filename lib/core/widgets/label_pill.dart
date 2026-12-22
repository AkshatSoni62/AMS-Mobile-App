import 'package:material_ui/material_ui.dart';

/// Small coloured label, like "Pending" or "Resolved".
class LabelPill extends StatelessWidget {
  const LabelPill({super.key, required this.text, required this.color});

  final String text;
  final MaterialColor color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(color: color.shade700, fontSize: 12)),
    );
  }
}

/// One step of a "tracking" box: title, small text, and an optional
/// "Current" label.
class TrackingStep extends StatelessWidget {
  const TrackingStep({
    super.key,
    required this.title,
    required this.subtitle,
    this.current = false,
  });

  final String title;
  final String subtitle;
  final bool current;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: current
          ? const LabelPill(text: 'Current', color: Colors.orange)
          : null,
    );
  }
}
