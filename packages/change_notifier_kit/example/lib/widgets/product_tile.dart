import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/formatting.dart';
import 'package:change_notifier_kit_example/widgets/product_thumbnail.dart';
import 'package:material_ui/material_ui.dart';

/// A product with its category, rating, and price.
class ProductTile extends StatelessWidget {
  const ProductTile(this.product, {super.key, this.trailing});

  final Product product;

  /// Shown after the price, such as a favorite button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: ProductThumbnail(product.category),
      title: Text(product.name),
      subtitle: Row(
        children: [
          Text('${product.category.label} · '),
          Icon(Icons.star_rounded, size: 14, color: theme.colorScheme.primary),
          Text(' ${product.rating.toStringAsFixed(1)}'),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(formatPrice(product.price), style: theme.textTheme.titleSmall),
          ?trailing,
        ],
      ),
    );
  }
}
