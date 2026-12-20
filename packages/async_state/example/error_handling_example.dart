// Maps errors to user-facing messages, reports them, and retries.
//
// Run: dart run example/error_handling_example.dart

import 'dart:async';

import 'package:async_state/async_state.dart';

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> productsState = const AsyncLoading<List<String>>();

/// The number of requests made so far.
int requests = 0;

Future<void> main() async {
  // Turns every error into a message the user can read. Configure it once,
  // at startup.
  configureAsyncState(
    errorInfoMapper: (Object error, StackTrace stackTrace) {
      if (error is TimeoutException) {
        return const ErrorInfo(
          message: 'The server took too long. Try again.',
          code: 'timeout',
        );
      }

      return const ErrorInfo(message: 'Something went wrong.');
    },
  );

  final FutureTask<List<String>> productsTask = FutureTask<List<String>>(
    build: fetchProducts,
    getState: () => productsState,
    setState: (AsyncState<List<String>> next) {
      productsState = next;
      printState(next);
    },
    onError: (Object error, StackTrace stackTrace) {
      print('Reported: $error');
    },
  );

  printState(productsState);

  // The first request fails. Awaiting the load throws its error too.
  try {
    await productsTask.refresh();
  } on TimeoutException {
    // The error state is already published.
  }

  // Retries the way an error screen would, through the error's onRetry.
  if (productsState case AsyncError<List<String>>(
    :final RetryCallback? onRetry,
  )) {
    onRetry?.call();
  }

  // Waits for the retry to finish.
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

/// Simulates a network request that times out the first time.
Future<List<String>> fetchProducts() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  requests++;
  if (requests == 1) throw TimeoutException('No response');

  return <String>['Lamp', 'Chair'];
}

// Output:
// Loading...
// Error: The server took too long. Try again.
// Reported: TimeoutException: No response
// Loading...
// Products: Lamp, Chair
