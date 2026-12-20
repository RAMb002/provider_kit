// Combines the states of two tasks into one, and reloads both together.
//
// Run: dart run example/combine_example.dart

import 'package:async_state/async_state.dart';

/// Everything the dashboard shows.
final class Dashboard {
  const Dashboard(this.movies, this.name);

  final List<String> movies;
  final String name;
}

/// The states the tasks load into.
///
/// In an app, these live in your state holder.
AsyncState<List<String>> moviesState = const AsyncLoading<List<String>>();
AsyncState<String> profileState = const AsyncLoading<String>();

/// One state for the whole dashboard, combined whenever it is read.
AsyncState<Dashboard> get dashboardState =>
    (moviesState, profileState).combineInto(Dashboard.new);

Future<void> main() async {
  final FutureTask<List<String>> moviesTask = FutureTask<List<String>>(
    build: fetchMovies,
    getState: () => moviesState,
    setState: (AsyncState<List<String>> next) {
      moviesState = next;
      printDashboard();
    },
  );

  final FutureTask<String> profileTask = FutureTask<String>(
    build: fetchName,
    getState: () => profileState,
    setState: (AsyncState<String> next) {
      profileState = next;
      printDashboard();
    },
  );

  // Reloads both tasks as one.
  final AsyncOperations dashboard = AsyncOperations.combine(<AsyncOperations>[
    moviesTask,
    profileTask,
  ]);

  printDashboard();
  await dashboard.refresh();

  moviesTask.dispose();
  profileTask.dispose();
}

/// Prints the dashboard the way a screen would show it.
void printDashboard() {
  final String text = dashboardState.maybeWhen(
    dataState: (Dashboard dashboard) =>
        '${dashboard.name} likes ${dashboard.movies.join(' and ')}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates a network request.
Future<List<String>> fetchMovies() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return <String>['Alien', 'Arrival'];
}

/// Simulates a slower network request.
Future<String> fetchName() async {
  await Future<void>.delayed(const Duration(milliseconds: 150));
  return 'Ada';
}

// Output:
// Loading...
// Loading...
// Ada likes Alien and Arrival
