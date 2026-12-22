import 'package:material_ui/material_ui.dart';

class ComingSoon extends StatelessWidget {
  const ComingSoon({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.construction_outlined,
              size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text('$label is coming soon'),
        ],
      ),
    );
  }
}
