// Loads the next page outside build with token(), and ignores the page when
// the list was replaced while it loaded.
//
// Run: dart run example/load_more_example.dart

import 'package:async_state/async_state.dart';

/// The category that `build` reads.
String category = 'Lamp';

/// The last page that was loaded.
int page = 1;

/// The state the task loads into.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> productsState = const AsyncLoading<List<String>>();

late final FutureTask<List<String>> productsTask;

Future<void> main() async {
  productsTask = FutureTask<List<String>>(
    build: () => fetchPage(category, page: 1),
    getState: () => productsState,
    setState: setProductsState,
  );

  printState(productsState);
  await productsTask.refresh();

  await loadNextPage();

  // The category changes while the next page loads.
  final Future<void> nextPage = loadNextPage();
  category = 'Chair';
  page = 1;
  await productsTask.rebuild();
  await nextPage;

  productsTask.dispose();
}

/// Appends the next page, unless the list was replaced while it loaded.
Future<void> loadNextPage() async {
  final AsyncTaskToken token = productsTask.token();

  final List<String> products = await fetchPage(category, page: page + 1);

  if (token.isOutdated) {
    print('Page ignored: the list was replaced while it loaded');
    return;
  }

  page++;
  setProductsState(
    AsyncData<List<String>>(<String>[...productsState.data, ...products]),
  );
}

/// Publishes [next] and prints it.
void setProductsState(AsyncState<List<String>> next) {
  productsState = next;
  printState(next);
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> products) => 'Products: ${products.join(', ')}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates a request for one page of products in [category].
Future<List<String>> fetchPage(String category, {required int page}) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return <String>['$category $page'];
}

// Output:
// Loading...
// Products: Lamp 1
// Products: Lamp 1, Lamp 2
// Loading...
// Page ignored: the list was replaced while it loaded
// Products: Chair 1
