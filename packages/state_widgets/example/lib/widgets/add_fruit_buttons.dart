import 'package:material_ui/material_ui.dart';
import 'package:state_widgets_example/notifier.dart';

/// Buttons that add an apple or an orange.
class AddFruitButtons extends StatelessWidget {
  const AddFruitButtons({
    super.key,
    required this.apples,
    required this.oranges,
  });

  final Notifier<int> apples;
  final Notifier<int> oranges;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            FilledButton(
              onPressed: () => apples.state++,
              child: const Text('Add apple'),
            ),
            FilledButton(
              onPressed: () => oranges.state++,
              child: const Text('Add orange'),
            ),
          ],
        ),
      ),
    );
  }
}
