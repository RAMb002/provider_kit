import 'package:material_ui/material_ui.dart';
import 'package:provider_kit_example/data/models.dart';

/// A heart that marks a product as a favorite.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.product, {super.key, required this.onPressed});

  final Product product;

  /// Disables the button when `null`.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: product.isFavorite
          ? 'Remove ${product.name} from favorites'
          : 'Add ${product.name} to favorites',
      onPressed: onPressed,
      icon: product.isFavorite
          ? Icon(
              Icons.favorite_rounded,
              color: Theme.of(context).colorScheme.error,
            )
          : const Icon(Icons.favorite_border_rounded),
    );
  }
}
