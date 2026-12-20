// Reuses one task class for several states by extending FutureTask.
//
// Run: dart run example/reusable_task_example.dart

import 'package:async_state/async_state.dart';

/// Loads the products of one [category].
final class ProductsTask extends FutureTask<List<String>> {
  ProductsTask({
    required this.category,
    required super.getState,
    required super.setState,
  });

  final String category;

  @override
  Future<List<String>> build() => fetchProducts(category);
}

/// The states the tasks load into.
///
/// In an app, these live in your state holders.
AsyncState<List<String>> lampsState = const AsyncLoading<List<String>>();
AsyncState<List<String>> chairsState = const AsyncLoading<List<String>>();

Future<void> main() async {
  final ProductsTask lampsTask = ProductsTask(
    category: 'lamps',
    getState: () => lampsState,
    setState: (AsyncState<List<String>> next) => lampsState = next,
  );

  final ProductsTask chairsTask = ProductsTask(
    category: 'chairs',
    getState: () => chairsState,
    setState: (AsyncState<List<String>> next) => chairsState = next,
  );

  await AsyncOperations.combine(<AsyncOperations>[lampsTask, chairsTask])
      .refresh();

  printState('Lamps', lampsState);
  printState('Chairs', chairsState);

  lampsTask.dispose();
  chairsTask.dispose();
}

/// Prints [state] with a [label], the way a screen would show it.
void printState(String label, AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> products) => products.join(', '),
    orElse: () => 'Loading...',
  );

  print('$label: $text');
}

/// Simulates a request for the products in [category].
Future<List<String>> fetchProducts(String category) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  return switch (category) {
    'lamps' => <String>['Desk lamp', 'Floor lamp'],
    _ => <String>['Office chair'],
  };
}

// Output:
// Lamps: Desk lamp, Floor lamp
// Chairs: Office chair
