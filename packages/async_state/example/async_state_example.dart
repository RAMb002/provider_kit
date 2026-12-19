import 'dart:async';

import 'package:async_state/async_state.dart';

/// A single-state owner: its whole state is one [AsyncState]. It uses only
/// `dart:async`; any state holder works the same way.
final class MoviesController {
  MoviesController({required this.genre}) {
    _moviesTask = FutureTask(
      build: () => _fetchMovies(genre: genre, query: _query),
      getState: () => _state,
      setState: (next) {
        _state = next;
        _changes.add(next);
      },
      loadingMessage: 'Loading movies',
    );
  }

  /// An input of the feature, passed as a parameter.
  final String genre;

  final StreamController<AsyncState<List<String>>> _changes =
      StreamController.broadcast();

  late final FutureTask<List<String>> _moviesTask;
  AsyncState<List<String>> _state = const AsyncLoading();
  String _query = '';

  Stream<AsyncState<List<String>>> get changes => _changes.stream;

  void search(String query) {
    if (_query == query) return;
    _query = query;
    _moviesTask.rebuild();
  }

  Future<void> refresh() => _moviesTask.refresh();

  void dispose() {
    _moviesTask.dispose();
    _changes.close();
  }

  static Future<List<String>> _fetchMovies({
    required String genre,
    required String query,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (query == 'fail') throw StateError('Search unavailable');
    const all = ['Alien', 'Arrival', 'Annihilation'];
    return all.where((title) => title.startsWith(query)).toList();
  }
}

Future<void> main() async {
  configureAsyncState(
    errorInfoMapper: (error, stackTrace) =>
        ErrorInfo(message: 'Could not load movies', code: '$error'),
  );

  final controller = MoviesController(genre: 'sci-fi');
  controller.changes.listen(print);

  await Future<void>.delayed(const Duration(milliseconds: 50));

  controller.search('Z'); // No match: AsyncData([]), not an empty state.
  await Future<void>.delayed(const Duration(milliseconds: 50));

  controller.search('fail'); // Mapped AsyncError.
  await Future<void>.delayed(const Duration(milliseconds: 50));

  controller.dispose();
}
