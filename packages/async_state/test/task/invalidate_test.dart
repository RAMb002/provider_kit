import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Creates a task whose builds the test finishes manually.
///
/// It lets the shared scenarios run on both kinds of task.
sealed class _Source {
  /// The number of builds so far.
  int get builds;

  /// Finishes the build at [index], or the latest one.
  void succeed(int data, {int? index});

  /// Fails the build at [index], or the latest one.
  void fail(Object error, {int? index});

  AsyncTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    Future<void> Function(Future<void> Function() refresh)? onRefresh,
  });
}

final class _FutureSource extends _Source {
  final List<Completer<int>> _loads = <Completer<int>>[];

  @override
  int get builds => _loads.length;

  @override
  void succeed(int data, {int? index}) {
    _loads[index ?? builds - 1].complete(data);
  }

  @override
  void fail(Object error, {int? index}) {
    _loads[index ?? builds - 1].completeError(error);
  }

  @override
  AsyncTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    Future<void> Function(Future<void> Function() refresh)? onRefresh,
  }) {
    return _FutureTask(
      build: () {
        final Completer<int> load = Completer<int>();
        _loads.add(load);
        return load.future;
      },
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
      onRefresh: onRefresh,
    );
  }
}

final class _StreamSource extends _Source {
  final List<StreamController<int>> _streams = <StreamController<int>>[];

  @override
  int get builds => _streams.length;

  @override
  void succeed(int data, {int? index}) {
    _streams[index ?? builds - 1].add(data);
  }

  @override
  void fail(Object error, {int? index}) {
    _streams[index ?? builds - 1].addError(error);
  }

  @override
  AsyncTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    Future<void> Function(Future<void> Function() refresh)? onRefresh,
  }) {
    return _StreamTask(
      build: () {
        final StreamController<int> stream = StreamController<int>();
        _streams.add(stream);
        return stream.stream;
      },
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
      onRefresh: onRefresh,
    );
  }
}

/// Passes every [refresh] through a callback of the test.
final class _FutureTask extends FutureTask<int> {
  _FutureTask({
    required super.build,
    required super.getState,
    required super.setState,
    super.onError,
    this._onRefresh,
  });

  final Future<void> Function(Future<void> Function() refresh)? _onRefresh;

  @override
  Future<void> refresh() {
    return _onRefresh?.call(super.refresh) ?? super.refresh();
  }
}

/// Passes every [refresh] through a callback of the test.
final class _StreamTask extends StreamTask<int> {
  _StreamTask({
    required super.build,
    required super.getState,
    required super.setState,
    super.onError,
    this._onRefresh,
  });

  final Future<void> Function(Future<void> Function() refresh)? _onRefresh;

  @override
  Future<void> refresh() {
    return _onRefresh?.call(super.refresh) ?? super.refresh();
  }
}

/// Tests [AsyncTask.invalidate].
void main() {
  group('invalidate', () {
    for (final (String name, _Source Function() createSource) in [
      ('FutureTask', _FutureSource.new),
      ('StreamTask', _StreamSource.new),
    ]) {
      group('on a $name', () {
        const TestError failure = TestError('load');

        late TestOwner<int> owner;
        late _Source source;
        late List<Object> errors;
        late AsyncTask<int> task;

        void createTask({
          AsyncState<int> initialState = const AsyncInitial<int>(),
          Future<void> Function(Future<void> Function() refresh)? onRefresh,
        }) {
          owner = TestOwner<int>(initialState);
          source = createSource();
          errors = <Object>[];
          task = source.createTask(
            owner,
            onError: (error, _) => errors.add(error),
            onRefresh: onRefresh,
          );
          addTearDown(task.dispose);
        }

        /// Creates a task that has loaded [data].
        Future<void> createLoadedTask(
          int data, {
          Future<void> Function(Future<void> Function() refresh)? onRefresh,
        }) async {
          createTask(onRefresh: onRefresh);
          task.startBuild();
          await pumpEventQueue();
          source.succeed(data);
          await pumpEventQueue();
          owner.published.clear();
        }

        /// Records whether [future] has completed.
        List<String> watch(Future<void> future) {
          final List<String> results = <String>[];
          future.then<void>(
            (_) => results.add('done'),
            onError: (Object error) => results.add('$error'),
          );
          return results;
        }

        setUp(createTask);

        group('after the data has loaded', () {
          test('loads again, and keeps the data meanwhile', () async {
            await createLoadedTask(1);

            task.invalidate().ignore();
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, isEmpty);

            source.succeed(2);
            await pumpEventQueue();

            expect(owner.published, [const AsyncData<int>(2)]);
          });

          test('starts the new build in a microtask', () async {
            await createLoadedTask(1);

            task.invalidate().ignore();
            expect(source.builds, 1);
            await pumpEventQueue();

            expect(source.builds, 2);
          });

          test('starts one build for several calls in a row', () async {
            await createLoadedTask(1);

            task
              ..invalidate().ignore()
              ..invalidate().ignore()
              ..refresh().ignore()
              ..invalidate().ignore();
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, [const AsyncData<int>(2)]);
          });

          test('loads again each time', () async {
            await createLoadedTask(1);

            for (int data = 2; data < 5; data++) {
              task.invalidate().ignore();
              await pumpEventQueue();
              source.succeed(data);
              await pumpEventQueue();
            }

            expect(source.builds, 4);
            expect(owner.state, const AsyncData<int>(4));
          });

          test('lets a later refresh join the new build', () async {
            await createLoadedTask(1);
            task.invalidate().ignore();
            await pumpEventQueue();

            task.refresh().ignore();
            await pumpEventQueue();

            // A stream is ready once it is opened, so this opens it again.
            expect(source.builds, source is _FutureSource ? 2 : 3);
          });

          test('keeps the data and reports the error when the new build '
              'fails', () async {
            await createLoadedTask(1);

            final List<String> result = watch(task.invalidate());
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();

            expect(owner.published, isEmpty);
            expect(errors, [failure]);
            // The error of an open stream reaches no caller.
            expect(result, [source is _FutureSource ? '$failure' : 'done']);
          });
        });

        group('while a build is running', () {
          test('replaces the first build', () async {
            task.startBuild();
            await pumpEventQueue();

            task.invalidate().ignore();
            await pumpEventQueue();
            source.succeed(1, index: 0);
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, [const AsyncLoading<int>()]);

            source.succeed(2);
            await pumpEventQueue();

            expect(owner.state, const AsyncData<int>(2));
          });

          test('ignores a result that arrives before the new build '
              'starts', () async {
            await createLoadedTask(1);
            task.refresh().ignore();
            await pumpEventQueue();

            source.succeed(2);
            task.invalidate().ignore();
            await pumpEventQueue();

            expect(source.builds, 3);
            expect(owner.published, isEmpty);
          });

          test('ignores the error of the replaced build', () async {
            await createLoadedTask(1);
            task.refresh().ignore();
            await pumpEventQueue();

            task.invalidate().ignore();
            await pumpEventQueue();
            source.fail(failure, index: 1);
            await pumpEventQueue();

            expect(errors, isEmpty);
            expect(owner.published, isEmpty);
          });

          test('replaces the build of an earlier invalidate', () async {
            await createLoadedTask(1);
            final List<String> first = watch(task.invalidate());
            await pumpEventQueue();

            task.invalidate().ignore();
            await pumpEventQueue();
            source
              ..succeed(2, index: 1)
              ..succeed(3);
            await pumpEventQueue();

            expect(source.builds, 3);
            expect(owner.published, [const AsyncData<int>(3)]);
            expect(first, ['done']);
          });
        });

        test('shows loading in place of an error', () async {
          task.startBuild();
          await pumpEventQueue();
          source.fail(failure);
          await pumpEventQueue();
          owner.published.clear();

          task.invalidate().ignore();
          await pumpEventQueue();
          source.succeed(2);
          await pumpEventQueue();

          expect(owner.published, [
            const AsyncLoading<int>(),
            const AsyncData<int>(2),
          ]);
        });

        group('before a requested build has started', () {
          test('shares the build of startBuild, and waits for it', () async {
            task.startBuild();
            final List<String> result = watch(task.invalidate());
            await pumpEventQueue();

            expect(source.builds, 1);
            // The wait for a stream ends when it is opened.
            expect(result, source is _FutureSource ? isEmpty : ['done']);

            source.succeed(1);
            await pumpEventQueue();
            expect(owner.state, const AsyncData<int>(1));
            expect(result, ['done']);
          });

          test('shares the build of a rebuild, which shows loading', () async {
            await createLoadedTask(1);

            task
              ..rebuild().ignore()
              ..invalidate().ignore();
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, [const AsyncLoading<int>()]);
          });

          test('lets a later rebuild take the new build over', () async {
            await createLoadedTask(1);

            final List<String> result = watch(task.invalidate());
            task.rebuild().ignore();
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, [const AsyncLoading<int>()]);

            source.succeed(2);
            await pumpEventQueue();
            expect(result, ['done']);
          });
        });

        group('when nothing was started', () {
          test('loads nothing', () async {
            final List<String> result = watch(task.invalidate());
            await pumpEventQueue();

            expect(source.builds, 0);
            expect(owner.published, isEmpty);
            expect(result, ['done']);
          });

          test('loads nothing for data that the owner started with', () async {
            createTask(initialState: const AsyncData<int>(1));

            task.invalidate().ignore();
            await pumpEventQueue();

            expect(source.builds, 0);
            expect(owner.state, const AsyncData<int>(1));
          });

          test('loads nothing after stopBuild', () async {
            await createLoadedTask(1);
            task
              ..stopBuild()
              ..invalidate().ignore();
            await pumpEventQueue();

            expect(source.builds, 1);

            task.startBuild();
            await pumpEventQueue();
            expect(source.builds, 2);
          });

          test('makes earlier tokens outdated', () {
            final AsyncTaskToken token = task.token();

            task.invalidate().ignore();

            expect(token.isOutdated, isTrue);
          });

          test('changes nothing about the first build', () async {
            createTask(initialState: const AsyncLoading<int>('Starting'));

            task
              ..invalidate().ignore()
              ..startBuild();
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(source.builds, 1);
            expect(owner.published, [const AsyncData<int>(1)]);
          });
        });

        group('callers that wait', () {
          test('for a refresh follow the new build', () async {
            createTask();
            final List<String> refresh = watch(task.refresh());
            final List<String> invalidate = watch(task.invalidate());
            if (source is _FutureSource) {
              await pumpEventQueue();
              source.succeed(1, index: 0);
              await pumpEventQueue();

              expect(refresh, isEmpty);
              expect(invalidate, isEmpty);
              source.succeed(2);
            }
            await pumpEventQueue();

            expect(refresh, ['done']);
            expect(invalidate, ['done']);
          });

          test('for ensureLoaded follow the new build', () async {
            task.startBuild();
            final Future<int> data = task.ensureLoaded();
            await pumpEventQueue();

            task.invalidate().ignore();
            await pumpEventQueue();
            source
              ..succeed(1, index: 0)
              ..succeed(2);

            expect(await data, 2);
          });

          test('are released when the task is stopped', () async {
            await createLoadedTask(1);

            final List<String> result = watch(task.invalidate());
            task.stopBuild();
            await pumpEventQueue();

            expect(result, ['done']);
            expect(source.builds, 1);
          });

          test('are released when the task is disposed', () async {
            await createLoadedTask(1);

            final List<String> result = watch(task.invalidate());
            task.dispose();
            await pumpEventQueue();

            expect(result, ['done']);
            expect(source.builds, 1);
          });
        });

        test('reports no uncaught error when nobody waits', () async {
          final List<Object> uncaught = <Object>[];

          await runZonedGuarded(() async {
            await createLoadedTask(1);
            // ignore: unawaited_futures
            task.invalidate();
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();
          }, (error, _) => uncaught.add(error));

          expect(uncaught, isEmpty);
          expect(errors, [failure]);
        });

        test('completes whenOutdated of the replaced build', () async {
          bool isOutdated = false;
          late final AsyncTask<int> cancellable;
          final TestOwner<int> owner = TestOwner<int>();
          int builds = 0;

          void build() {
            if (++builds > 1) return;
            cancellable.whenOutdated.then((_) => isOutdated = true);
          }

          cancellable = source is _FutureSource
              ? FutureTask<int>(
                  build: () {
                    build();
                    return Completer<int>().future;
                  },
                  getState: owner.getState,
                  setState: owner.setState,
                )
              : StreamTask<int>(
                  build: () {
                    build();
                    return StreamController<int>().stream;
                  },
                  getState: owner.getState,
                  setState: owner.setState,
                );
          addTearDown(cancellable.dispose);
          cancellable.startBuild();
          await pumpEventQueue();
          expect(isOutdated, isFalse);

          cancellable.invalidate().ignore();
          await pumpEventQueue();

          expect(isOutdated, isTrue);
          expect(builds, 2);
        });

        test('makes earlier tokens outdated at once', () async {
          await createLoadedTask(1);
          final AsyncTaskToken token = task.token();

          task.invalidate().ignore();

          expect(token.isOutdated, isTrue);
        });

        test('has no effect after dispose', () async {
          await createLoadedTask(1);
          task.dispose();

          await task.invalidate();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);
        });

        group('with an overridden refresh', () {
          test('leaves the override alone after dispose', () async {
            int refreshes = 0;
            await createLoadedTask(
              1,
              onRefresh: (refresh) {
                refreshes++;
                return refresh();
              },
            );
            task.dispose();

            await task.invalidate();

            expect(refreshes, 0);
          });

          test('goes through the override once', () async {
            int refreshes = 0;
            await createLoadedTask(
              1,
              onRefresh: (refresh) {
                refreshes++;
                return refresh();
              },
            );

            task.invalidate().ignore();
            await pumpEventQueue();

            expect(refreshes, 1);
            expect(source.builds, 2);
          });

          test('returns the future of the override', () async {
            final Completer<void> end = Completer<void>();
            await createLoadedTask(
              1,
              onRefresh: (refresh) async {
                refresh().ignore();
                await end.future;
              },
            );

            final List<String> result = watch(task.invalidate());
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();
            expect(result, isEmpty);

            end.complete();
            await pumpEventQueue();
            expect(result, ['done']);
          });

          test('replaces the running build also when the override refreshes '
              'later', () async {
            final Completer<void> delay = Completer<void>();
            createTask(
              onRefresh: (refresh) async {
                await delay.future;
                await refresh();
              },
            );
            task.startBuild();
            await pumpEventQueue();

            task.invalidate().ignore();
            await pumpEventQueue();
            expect(source.builds, 1);

            delay.complete();
            await pumpEventQueue();
            source
              ..succeed(1, index: 0)
              ..succeed(2);
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, [
              const AsyncLoading<int>(),
              const AsyncData<int>(2),
            ]);
          });

          test('reports no uncaught error when the override fails', () async {
            final List<Object> uncaught = <Object>[];

            await runZonedGuarded(() async {
              await createLoadedTask(
                1,
                onRefresh: (refresh) async {
                  refresh().ignore();
                  throw failure;
                },
              );
              // ignore: unawaited_futures
              task.invalidate();
              await pumpEventQueue();
            }, (error, _) => uncaught.add(error));

            expect(uncaught, isEmpty);
          });
        });
      });
    }

    test('cancels the old stream, and opens a new one', () async {
      final TestOwner<int> owner = TestOwner<int>();
      final List<StreamController<int>> streams = <StreamController<int>>[];
      final StreamTask<int> task = StreamTask<int>(
        build: () {
          final StreamController<int> stream = StreamController<int>();
          streams.add(stream);
          return stream.stream;
        },
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();
      streams.single.add(1);
      await pumpEventQueue();

      await task.invalidate();

      expect(streams, hasLength(2));
      expect(streams.first.hasListener, isFalse);
      expect(streams.last.hasListener, isTrue);
      expect(owner.state, const AsyncData<int>(1));
    });

    test('loads the item that was added while a refresh was running', () async {
      final TestOwner<List<String>> owner = TestOwner<List<String>>();
      final List<String> server = <String>['milk'];
      final List<Completer<void>> requests = <Completer<void>>[];
      final FutureTask<List<String>> task = FutureTask<List<String>>(
        build: () async {
          final List<String> items = List<String>.of(server);
          final Completer<void> request = Completer<void>();
          requests.add(request);
          await request.future;
          return items;
        },
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();
      requests.last.complete();
      await pumpEventQueue();

      final Future<void> refresh = task.refresh();
      server.add('bread');
      final Future<void> invalidate = task.invalidate();
      requests.last.complete();
      await pumpEventQueue();
      requests.last.complete();
      await Future.wait(<Future<void>>[refresh, invalidate]);

      expect(owner.state, isA<AsyncData<List<String>>>());
      expect(owner.state.data, <String>['milk', 'bread']);
    });
  });
}
