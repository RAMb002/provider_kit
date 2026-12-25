import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/cart.dart';
import 'package:provider_kit_example/data/catalog.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/examples/state/cart_example.dart';
import 'package:provider_kit_example/widgets/cart_widgets.dart';
import 'package:provider_kit_example/widgets/delivery_widgets.dart';

/// `StateBuilder.combine`: the total follows two provided notifiers. The
/// delivery option is a `StateField`, provided without a notifier class.
class CheckoutExample extends StatelessWidget {
  const CheckoutExample({super.key});

  @override
  Widget build(BuildContext context) {
    final Product product = featuredProducts.first;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => CartNotifier(Cart({product: 1})),
        ),
        ChangeNotifierProvider(
          create: (context) => StateField(DeliveryOption.standard),
        ),
      ],
      child: ListView(
        children: [
          StateBuilder.select(
            source: (context) => context.source<CartNotifier>(),
            selector: (state) => state.quantityOf(product),
            builder: (context, quantity, child) => CartItemTile(
              product: product,
              quantity: quantity,
              onAdd: () => context.read<CartNotifier>().add(product),
              onRemove: () => context.read<CartNotifier>().remove(product),
            ),
          ),
          const Divider(),
          StateBuilder(
            source: (context) => context.source<StateField<DeliveryOption>>(),
            builder: (context, option, child) => DeliveryOptionPicker(
              selected: option,
              onChanged: (option) =>
                  context.read<StateField<DeliveryOption>>().state = option,
            ),
          ),
          StateBuilder.combine(
            source: (context) => (
              subtotal: context.source<CartNotifier>().watch.total,
              option: context.source<StateField<DeliveryOption>>().watch,
            ),
            builder: (context, order, child) =>
                OrderTotalCard(subtotal: order.subtotal, option: order.option),
          ),
        ],
      ),
    );
  }
}
