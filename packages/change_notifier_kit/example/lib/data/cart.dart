import 'package:change_notifier_kit_example/data/models.dart';

/// How many of each product a cart holds.
class Cart {
  const Cart([this._quantities = const {}]);

  final Map<Product, int> _quantities;

  int quantityOf(Product product) => _quantities[product] ?? 0;

  int get itemCount => _quantities.values.fold(0, (sum, count) => sum + count);

  double get total => _quantities.entries.fold(
    0,
    (sum, entry) => sum + entry.key.price * entry.value,
  );

  @override
  String toString() =>
      'Cart($itemCount items, total ${total.toStringAsFixed(2)})';

  Cart withQuantity(Product product, int quantity) {
    return Cart({
      for (final MapEntry<Product, int> entry in _quantities.entries)
        if (entry.key != product) entry.key: entry.value,
      if (quantity > 0) product: quantity,
    });
  }
}
