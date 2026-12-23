// Waits for a task's data in a method with ensureLoaded(), which loads it only
// when needed.
//
// Run: dart run example/ensure_loaded_example.dart

import 'package:async_state/async_state.dart';

/// Whether the simulated request fails.
bool isOffline = true;

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> cartState = const AsyncLoading<List<String>>();

late final FutureTask<List<String>> cartTask;

Future<void> main() async {
  cartTask = FutureTask<List<String>>(
    build: fetchCart,
    getState: () => cartState,
    setState: setCartState,
  );

  printState(cartState);

  // Waits for the load that is already running, which fails.
  await checkout();

  // Loads the cart again, because the last load failed.
  isOffline = false;
  await checkout();

  // Uses the loaded cart, without another request.
  await checkout();

  cartTask.dispose();
}

/// Orders the cart, once it is loaded.
Future<void> checkout() async {
  try {
    final List<String> cart = await cartTask.ensureLoaded();
    print('Ordered: ${cart.join(', ')}');
  } catch (error) {
    print('Checkout failed: $error');
  }
}

/// Publishes [next] and prints it.
void setCartState(AsyncState<List<String>> next) {
  cartState = next;
  printState(next);
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> cart) => 'Cart: ${cart.join(', ')}',
    errorState: (ErrorInfo errorInfo, _, _, _) => 'Error: ${errorInfo.message}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates a request for the cart.
Future<List<String>> fetchCart() async {
  print('Requesting the cart');
  await Future<void>.delayed(const Duration(milliseconds: 100));

  if (isOffline) throw Exception('No connection');
  return <String>['Lamp', 'Chair'];
}

// Output:
// Loading...
// Requesting the cart
// Error: Exception: No connection
// Checkout failed: Exception: No connection
// Loading...
// Requesting the cart
// Cart: Lamp, Chair
// Ordered: Lamp, Chair
// Ordered: Lamp, Chair
