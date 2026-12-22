import 'package:change_notifier_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// A row of chips that picks one category, or all of them.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final Category? selected;
  final ValueChanged<Category?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final Category category in Category.values)
            ChoiceChip(
              label: Text(category.label),
              selected: selected == category,
              onSelected: (_) => onSelected(category),
            ),
        ],
      ),
    );
  }
}
