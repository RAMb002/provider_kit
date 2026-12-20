// Loads again with refresh() and loads for a new input with rebuild().
//
// Run: dart run example/refresh_and_rebuild_example.dart

import 'package:async_state/async_state.dart';

/// The search query that `build` reads.
String query = 'la';

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> resultsState = const AsyncLoading<List<String>>();

Future<void> main() async {
  final FutureTask<List<String>> searchTask = FutureTask<List<String>>(
    build: () => search(query),
    getState: () => resultsState,
    setState: (AsyncState<List<String>> next) {
      resultsState = next;
      printState(next);
    },
  );

  printState(resultsState);
  await searchTask.refresh();

  print('-- refresh(): same query, the results stay visible');
  await searchTask.refresh();

  print('-- rebuild(): the query changed, the old results are replaced');
  query = 'lam';
  await searchTask.rebuild();

  searchTask.dispose();
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> results) => 'Results: ${results.join(', ')}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates a search request.
Future<List<String>> search(String query) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  const List<String> catalog = <String>['Lamp', 'Label', 'Chair'];
  return <String>[
    for (final String product in catalog)
      if (product.toLowerCase().startsWith(query)) product,
  ];
}

// Output:
// Loading...
// Results: Lamp, Label
// -- refresh(): same query, the results stay visible
// Results: Lamp, Label
// -- rebuild(): the query changed, the old results are replaced
// Loading...
// Results: Lamp
