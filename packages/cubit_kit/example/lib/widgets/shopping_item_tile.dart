import 'package:cubit_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// An item of the shopping list, with a button that removes it.
class ShoppingItemTile extends StatelessWidget {
  const ShoppingItemTile(
    this.item, {
    super.key,
    required this.isRemoving,
    required this.onRemove,
  });

  final ShoppingItem item;

  /// Shows a spinner in place of the button.
  final bool isRemoving;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(item.name),
      trailing: IconButton(
        tooltip: 'Remove ${item.name}',
        onPressed: isRemoving ? null : onRemove,
        icon: isRemoving
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.delete_outline_rounded),
      ),
    );
  }
}
