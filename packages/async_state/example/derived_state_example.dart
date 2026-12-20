// Derives a filtered state with mapData(), without storing a second copy.
//
// Run: dart run example/derived_state_example.dart

import 'package:async_state/async_state.dart';

/// A product in the catalog.
final class Product {
  const Product(this.name, {required this.inStock});

  final String name;
  final bool inStock;
}

/// The state the task loads into: every product.
///
/// In an app, this lives in your state holder.
AsyncState<List<Product>> productsState = const AsyncLoading<List<Product>>();

/// The products in stock, derived from [productsState] whenever it is read.
AsyncState<List<Product>> get inStockState => productsState.mapData(
  (List<Product> products) =>
      products.where((Product product) => product.inStock).toList(),
);

Future<void> main() async {
  final FutureTask<List<Product>> productsTask = FutureTask<List<Product>>(
    build: fetchProducts,
    getState: () => productsState,
    setState: (AsyncState<List<Product>> next) => productsState = next,
  );

  printState('All', productsState);
  printState('In stock', inStockState);

  await productsTask.refresh();

  printState('All', productsState);
  printState('In stock', inStockState);

  productsTask.dispose();
}

/// Prints [state] with a [label], the way a screen would show it.
void printState(String label, AsyncState<List<Product>> state) {
  final String text = state.maybeWhen(
    dataState: (List<Product> products) =>
        products.map((Product product) => product.name).join(', '),
    orElse: () => 'Loading...',
  );

  print('$label: $text');
}

/// Simulates a network request.
Future<List<Product>> fetchProducts() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return const <Product>[
    Product('Lamp', inStock: true),
    Product('Chair', inStock: false),
    Product('Desk', inStock: true),
  ];
}

// Output:
// All: Loading...
// In stock: Loading...
// All: Lamp, Chair, Desk
// In stock: Lamp, Desk
