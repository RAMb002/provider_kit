import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/cart.dart';
import 'package:provider_kit_example/data/catalog.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/widgets/cart_widgets.dart';
import 'package:provider_kit_example/widgets/feedback.dart';
import 'package:provider_kit_example/widgets/formatting.dart';

/// Holds the cart, and changes it through its methods.
class CartNotifier extends StateNotifier<Cart> {
  CartNotifier([super.cart = const Cart()]);

  void add(Product product) {
    state = state.withQuantity(product, state.quantityOf(product) + 1);
  }

  void remove(Product product) {
    state = state.withQuantity(product, state.quantityOf(product) - 1);
  }

  /// Places the order, and empties the cart.
  Cart checkout() {
    final Cart order = state;
    state = const Cart();
    return order;
  }
}

/// `context.source`, with `StateBuilder.select` rebuilding each part of the
/// screen only when its own part of the state changes.
class CartExample extends StatelessWidget {
  const CartExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CartNotifier(),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                for (final Product product in featuredProducts)
                  // Rebuilds only when this product's quantity changes.
                  StateBuilder.select(
                    source: (context) => context.source<CartNotifier>(),
                    selector: (state) => state.quantityOf(product),
                    builder: (context, quantity, child) => CartItemTile(
                      product: product,
                      quantity: quantity,
                      onAdd: () => context.read<CartNotifier>().add(product),
                      onRemove: () =>
                          context.read<CartNotifier>().remove(product),
                    ),
                  ),
              ],
            ),
          ),
          // Rebuilds only when the item count or the total changes.
          StateBuilder.select(
            source: (context) => context.source<CartNotifier>(),
            selector: (state) => (count: state.itemCount, total: state.total),
            builder: (context, summary, child) => CartSummaryBar(
              itemCount: summary.count,
              total: summary.total,
              onCheckout: () => _checkout(context),
            ),
          ),
        ],
      ),
    );
  }

  void _checkout(BuildContext context) {
    final Cart order = context.read<CartNotifier>().checkout();
    showMessage(context, 'Order placed for ${formatPrice(order.total)}.');
  }
}
