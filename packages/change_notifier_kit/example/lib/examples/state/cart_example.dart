import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/cart.dart';
import 'package:change_notifier_kit_example/data/catalog.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/cart_widgets.dart';
import 'package:change_notifier_kit_example/widgets/feedback.dart';
import 'package:change_notifier_kit_example/widgets/formatting.dart';
import 'package:material_ui/material_ui.dart';

/// Holds the cart, and changes it through its methods.
class CartNotifier extends StateNotifier<Cart> {
  CartNotifier() : super(const Cart());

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

/// `StateNotifier`, with `StateBuilder.select` rebuilding each part of the
/// screen only when its own part of the state changes.
class CartExample extends StatefulWidget {
  const CartExample({super.key});

  @override
  State<CartExample> createState() => _CartExampleState();
}

class _CartExampleState extends State<CartExample>
    with StateResourcesMixin<CartExample> {
  late final CartNotifier cart = CartNotifier().disposeWith(this);

  void _checkout() {
    final Cart order = cart.checkout();
    showMessage(context, 'Order placed for ${formatPrice(order.total)}.');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            children: [
              for (final Product product in featuredProducts)
                // Rebuilds only when this product's quantity changes.
                StateBuilder.select(
                  source: (context) => cart,
                  selector: (state) => state.quantityOf(product),
                  builder: (context, quantity, child) => CartItemTile(
                    product: product,
                    quantity: quantity,
                    onAdd: () => cart.add(product),
                    onRemove: () => cart.remove(product),
                  ),
                ),
            ],
          ),
        ),
        // Rebuilds only when the item count or the total changes.
        StateBuilder.select(
          source: (context) => cart,
          selector: (state) => (count: state.itemCount, total: state.total),
          builder: (context, summary, child) => CartSummaryBar(
            itemCount: summary.count,
            total: summary.total,
            onCheckout: _checkout,
          ),
        ),
      ],
    );
  }
}
