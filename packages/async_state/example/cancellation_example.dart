// Cancels outdated requests with whenOutdated while the user types.
//
// Run: dart run example/cancellation_example.dart

import 'dart:async';

import 'package:async_state/async_state.dart';

/// The search query that `build` reads.
String query = '';

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> resultsState = const AsyncInitial<List<String>>();

late final FutureTask<List<String>> searchTask;

Future<void> main() async {
  searchTask = FutureTask<List<String>>(
    build: () => search(query, cancelled: searchTask.whenOutdated),
    getState: () => resultsState,
    setState: (AsyncState<List<String>> next) {
      resultsState = next;
      printState(next);
    },
    startInitialBuild: false,
  );

  // The user types "lam" quickly. Each keystroke replaces the search
  // before its request completes.
  await type('l');
  await type('la');
  query = 'lam';
  await searchTask.rebuild();

  searchTask.dispose();
}

/// Searches for [text], then waits less than a request takes.
Future<void> type(String text) async {
  query = text;
  searchTask.rebuild().ignore();
  await Future<void>.delayed(const Duration(milliseconds: 30));
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String? text = state.whenOrNull(
    dataState: (List<String> results) => 'Results: ${results.join(', ')}',
  );

  if (text != null) print(text);
}

/// Simulates a search request that stops as soon as [cancelled] completes.
///
/// A real HTTP client is cancelled the same way. See the README for an
/// example with `dio`.
Future<List<String>> search(String query, {Future<void>? cancelled}) {
  print('Request "$query" sent');

  final Completer<List<String>> response = Completer<List<String>>();

  Timer(const Duration(milliseconds: 100), () {
    if (response.isCompleted) return;
    response.complete(<String>['Lamp']);
  });

  cancelled?.then((void _) {
    if (response.isCompleted) return;
    print('Request "$query" cancelled');
    response.completeError(const RequestCancelled());
  });

  return response.future;
}

/// The error a cancelled request completes with.
///
/// The task ignores it, because the build is already outdated.
final class RequestCancelled implements Exception {
  const RequestCancelled();
}

// Output:
// Request "l" sent
// Request "l" cancelled
// Request "la" sent
// Request "la" cancelled
// Request "lam" sent
// Results: Lamp
