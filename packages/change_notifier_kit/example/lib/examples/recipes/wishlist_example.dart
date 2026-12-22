import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/favorite_button.dart';
import 'package:change_notifier_kit_example/widgets/feedback.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a favorite at once, and rolls it back if saving fails.
class WishlistNotifier extends FutureNotifier<List<Product>>
    with NotifierResourcesMixin {
  WishlistNotifier(this.api);

  final ShopApi api;

  late final Mutation<void> favoriteMutation = mutation();

  @override
  Future<List<Product>> build() => api.fetchProducts();

  Future<void> toggleFavorite(Product product) async {
    final List<Product> previous = data;
    final List<Product> optimistic = [
      for (final Product item in previous)
        item.id == product.id
            ? item.copyWith(isFavorite: !item.isFavorite)
            : item,
    ];
    setData(optimistic);

    await favoriteMutation.run(
      () => api.setFavorite(product.id, isFavorite: !product.isFavorite),
      onError: (error, stackTrace) {
        // Roll back, unless a newer state replaced the optimistic one.
        if (identical(dataOrNull, optimistic)) setData(previous);
      },
    );
  }
}

/// Optimistic updates: the heart fills at once, and empties again with a
/// message if saving fails.
class WishlistExample extends StatefulWidget {
  const WishlistExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<WishlistExample> createState() => _WishlistExampleState();
}

class _WishlistExampleState extends State<WishlistExample>
    with StateResourcesMixin<WishlistExample> {
  late final WishlistNotifier wishlist = WishlistNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return StateListener(
      source: (context) => wishlist.favoriteMutation,
      listener: (context, state) {
        if (state.isError) {
          showMessage(context, "Couldn't save your favorite. It was undone.");
        }
      },
      child: AsyncStateBuilder(
        source: (context) => wishlist,
        dataBuilder: (context, products, child) => ProductListView(
          products,
          onRefresh: wishlist.refresh,
          trailingBuilder: (product) => FavoriteButton(
            product,
            onPressed: () => wishlist.toggleFavorite(product),
          ),
        ),
      ),
    );
  }
}
