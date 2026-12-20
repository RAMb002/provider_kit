// Loads products with a FutureTask and prints every state it publishes.
//
// Run: dart run example/async_state_example.dart

import 'package:async_state/async_state.dart';

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> productsState = const AsyncLoading<List<String>>();

Future<void> main() async {
  final FutureTask<List<String>> productsTask = FutureTask<List<String>>(
    build: fetchProducts,
    getState: () => productsState,
    setState: (AsyncState<List<String>> next) {
      productsState = next;
      printState(next);
    },
  );

  printState(productsState);

  // Waits for the first load.
  await productsTask.refresh();

  productsTask.dispose();
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.when(
    initialState: () => 'Nothing loaded yet',
    loadingState: (String? message, double? progress) => 'Loading...',
    dataState: (List<String> products) => 'Products: ${products.join(', ')}',
    errorState: (
      ErrorInfo errorInfo,
      Object error,
      StackTrace stackTrace,
      RetryCallback? onRetry,
    ) => 'Error: ${errorInfo.message}',
  );

  print(text);
}

/// Simulates a network request.
Future<List<String>> fetchProducts() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return <String>['Lamp', 'Chair'];
}

// Output:
// Loading...
// Products: Lamp, Chair
