import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/cart.dart';
import 'package:cubit_kit_example/data/catalog.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/widgets/cart_widgets.dart';
import 'package:cubit_kit_example/widgets/feedback.dart';
import 'package:cubit_kit_example/widgets/formatting.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Holds the cart, and changes it through its methods.
class CartCubit extends SourceCubit<Cart> {
  CartCubit() : super(const Cart());

  void add(Product product) {
    emit(state.withQuantity(product, state.quantityOf(product) + 1));
  }

  void remove(Product product) {
    emit(state.withQuantity(product, state.quantityOf(product) - 1));
  }

  /// Places the order, and empties the cart.
  Cart checkout() {
    final Cart order = state;
    emit(const Cart());
    return order;
  }
}

/// `SourceCubit`, with `StateBuilder.select` rebuilding each part of the
/// screen only when its own part of the state changes.
class CartExample extends StatelessWidget {
  const CartExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CartCubit(),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                for (final Product product in featuredProducts)
                  // Rebuilds only when this product's quantity changes.
                  StateBuilder.select(
                    source: (context) => context.source<CartCubit>(),
                    selector: (state) => state.quantityOf(product),
                    builder: (context, quantity, child) => CartItemTile(
                      product: product,
                      quantity: quantity,
                      onAdd: () => context.read<CartCubit>().add(product),
                      onRemove: () => context.read<CartCubit>().remove(product),
                    ),
                  ),
              ],
            ),
          ),
          // Rebuilds only when the item count or the total changes.
          StateBuilder.select(
            source: (context) => context.source<CartCubit>(),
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
    final Cart order = context.read<CartCubit>().checkout();
    showMessage(context, 'Order placed for ${formatPrice(order.total)}.');
  }
}
