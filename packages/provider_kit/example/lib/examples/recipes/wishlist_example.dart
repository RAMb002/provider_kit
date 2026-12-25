import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/favorite_button.dart';
import 'package:provider_kit_example/widgets/feedback.dart';
import 'package:provider_kit_example/widgets/product_list_view.dart';

/// Shows a favorite at once, and undoes it if saving fails.
class WishlistNotifier extends FutureNotifier<List<Product>> {
  WishlistNotifier(this.api);

  final ShopApi api;

  /// One mutation for each product, so that they are saved independently.
  late final MutationGroup<void> favoriteMutations = mutationGroup();

  @override
  Future<List<Product>> build() => api.fetchProducts();

  Future<void> toggleFavorite(Product product) async {
    final bool isFavorite = !product.isFavorite;
    _setFavorite(product.id, isFavorite);

    await favoriteMutations(product.id).run(
      () => api.setFavorite(product.id, isFavorite: isFavorite),
      onError: (error, stackTrace) => _setFavorite(product.id, !isFavorite),
    );
  }

  void _setFavorite(int id, bool isFavorite) {
    final List<Product>? products = dataOrNull;
    if (products == null) return;

    setData([
      for (final Product product in products)
        product.id == id ? product.copyWith(isFavorite: isFavorite) : product,
    ]);
  }
}

/// Optimistic updates: the heart fills at once, and empties again with a
/// message if saving fails.
class WishlistExample extends StatelessWidget {
  const WishlistExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => WishlistNotifier(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<WishlistNotifier>(),
        dataBuilder: (context, products, child) => ProductListView(
          products,
          onRefresh: () => context.read<WishlistNotifier>().refresh(),
          trailingBuilder: _WishlistButton.new,
        ),
      ),
    );
  }
}

/// The heart of one product, disabled while it is saved.
class _WishlistButton extends StatelessWidget {
  const _WishlistButton(this.product);

  final Product product;

  @override
  Widget build(BuildContext context) {
    return StateConsumer(
      source: (context) =>
          context.source<WishlistNotifier>().favoriteMutations(product.id),
      listener: (context, save) {
        if (save.isError) {
          showMessage(context, "Couldn't save your favorite. It was undone.");
        }
      },
      builder: (context, save, child) => FavoriteButton(
        product,
        onPressed: save.isLoading
            ? null
            : () => context.read<WishlistNotifier>().toggleFavorite(product),
      ),
    );
  }
}
