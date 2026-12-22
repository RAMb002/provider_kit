import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/formatting.dart';
import 'package:change_notifier_kit_example/widgets/product_thumbnail.dart';
import 'package:material_ui/material_ui.dart';

/// A product with buttons to change how many are in the cart.
class CartItemTile extends StatelessWidget {
  const CartItemTile({
    super.key,
    required this.product,
    required this.quantity,
    required this.onAdd,
    required this.onRemove,
  });

  final Product product;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: ProductThumbnail(product.category),
      title: Text(product.name),
      subtitle: Text(formatPrice(product.price)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Remove ${product.name}',
            onPressed: quantity == 0 ? null : onRemove,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 24,
            child: Text('$quantity', textAlign: TextAlign.center),
          ),
          IconButton(
            tooltip: 'Add ${product.name}',
            onPressed: onAdd,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}

/// The bar at the bottom of the cart.
class CartSummaryBar extends StatelessWidget {
  const CartSummaryBar({
    super.key,
    required this.itemCount,
    required this.total,
    required this.onCheckout,
  });

  final int itemCount;
  final double total;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      itemCount == 1 ? '1 item' : '$itemCount items',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(formatPrice(total), style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              FilledButton(
                onPressed: itemCount == 0 ? null : onCheckout,
                child: const Text('Checkout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
