// Shows cached data with publish() while fresh data loads.
//
// Run: dart run example/cached_data_example.dart

import 'package:async_state/async_state.dart';

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> productsState = const AsyncLoading<List<String>>();

late final FutureTask<List<String>> productsTask;

Future<void> main() async {
  productsTask = FutureTask<List<String>>(
    build: () async {
      final List<String>? cached = await readCachedProducts();

      if (cached != null) {
        productsTask.publish(AsyncData<List<String>>(cached));
      }

      return fetchProducts();
    },
    getState: () => productsState,
    setState: (AsyncState<List<String>> next) {
      productsState = next;
      printState(next);
    },
  );

  printState(productsState);
  await productsTask.refresh();

  productsTask.dispose();
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> products) => 'Products: ${products.join(', ')}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates reading the products saved last time.
Future<List<String>?> readCachedProducts() async {
  await Future<void>.delayed(const Duration(milliseconds: 10));
  return <String>['Lamp'];
}

/// Simulates a network request.
Future<List<String>> fetchProducts() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return <String>['Lamp', 'Chair'];
}

// Output:
// Loading...
// Products: Lamp
// Products: Lamp, Chair
