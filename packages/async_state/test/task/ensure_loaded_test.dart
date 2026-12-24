import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/controlled_builds.dart';
import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Creates a task whose loads the test finishes manually.
///
/// It lets the shared scenarios run on both kinds of task.
sealed class _Source {
  /// Called at the start of every build.
  void Function()? onBuild;

  /// The number of builds so far.
  int get loads;

  /// Finishes the load at [index], or the latest one.
  void succeed(int data, {int? index});

  /// Fails the load at [index], or the latest one.
  void fail(Object error, {StackTrace? stackTrace, int? index});

  AsyncTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool startBuild = true,
  });

  /// Creates a task that counts its [refresh] calls through an override.
  _CountsRefreshes createCountingTask(TestOwner<int> owner);
}

final class _FutureSource extends _Source {
  final ControlledBuilds<int> _builds = ControlledBuilds<int>();

  @override
  int get loads => _builds.count;

  Future<int> _build() {
    onBuild?.call();
    return _builds.call();
  }

  @override
  void succeed(int data, {int? index}) {
    _builds.calls[index ?? loads - 1].complete(data);
  }

  @override
  void fail(Object error, {StackTrace? stackTrace, int? index}) {
    _builds.calls[index ?? loads - 1].completeError(error, stackTrace);
  }

  @override
  FutureTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool startBuild = true,
  }) {
    final FutureTask<int> task = FutureTask<int>(
      build: _build,
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
    );
    if (startBuild) task.startBuild();

    return task;
  }

  @override
  _CountingFutureTask createCountingTask(TestOwner<int> owner) {
    return _CountingFutureTask(
      build: _build,
      getState: owner.getState,
      setState: owner.setState,
    );
  }
}

final class _StreamSource extends _Source {
  final List<StreamController<int>> controllers = <StreamController<int>>[];

  @override
  int get loads => controllers.length;

  Stream<int> _build() {
    onBuild?.call();
    controllers.add(StreamController<int>());
    return controllers.last.stream;
  }

  @override
  void succeed(int data, {int? index}) {
    controllers[index ?? loads - 1].add(data);
  }

  @override
  void fail(Object error, {StackTrace? stackTrace, int? index}) {
    controllers[index ?? loads - 1].addError(error, stackTrace);
  }

  @override
  StreamTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    bool startBuild = true,
  }) {
    final StreamTask<int> task = StreamTask<int>(
      build: _build,
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
    );
    if (startBuild) task.startBuild();

    return task;
  }

  @override
  _CountingStreamTask createCountingTask(TestOwner<int> owner) {
    return _CountingStreamTask(
      build: _build,
      getState: owner.getState,
      setState: owner.setState,
    );
  }
}

mixin _CountsRefreshes on AsyncTask<int> {
  int refreshes = 0;

  @override
  Future<void> refresh() {
    refreshes++;
    return super.refresh();
  }
}

final class _CountingFutureTask = FutureTask<int> with _CountsRefreshes;
final class _CountingStreamTask = StreamTask<int> with _CountsRefreshes;

/// Restores a cached value once the task is initialized, as a cache mixin
/// would.
final class _CachedTask extends FutureTask<int> {
  _CachedTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  void onInitialize() {
    super.onInitialize();
    publish(const AsyncData<int>(100));
  }
}

/// A refresh that does nothing, against the contract of [AsyncTask.refresh].
final class _IdleRefreshTask extends FutureTask<int> {
  _IdleRefreshTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  // ignore: must_call_super
  Future<void> refresh() async {}
}

/// The outcome of a future, so a test can check that it is still pending.
final class _Outcome<T> {
  _Outcome(Future<T> future) {
    future.then<void>(
      (T value) {
        isDone = true;
        data = value;
      },
      onError: (Object failure, StackTrace trace) {
        isDone = true;
        error = failure;
        stackTrace = trace;
      },
    );
  }

  bool isDone = false;
  T? data;
  Object? error;
  StackTrace? stackTrace;
}

/// Matches an [_Outcome] that completed with [data].
Matcher _hasData(Object? data) {
  return isA<_Outcome<Object?>>()
      .having((_Outcome<Object?> it) => it.isDone, 'isDone', isTrue)
      .having((_Outcome<Object?> it) => it.error, 'error', isNull)
      .having((_Outcome<Object?> it) => it.data, 'data', data);
}

/// Matches an [_Outcome] that failed with [error].
Matcher _hasError(Object? error) {
  return isA<_Outcome<Object?>>()
      .having((_Outcome<Object?> it) => it.isDone, 'isDone', isTrue)
      .having((_Outcome<Object?> it) => it.error, 'error', error);
}

final Matcher _isPending = isA<_Outcome<Object?>>().having(
  (_Outcome<Object?> it) => it.isDone,
  'isDone',
  isFalse,
);

void main() {
  late List<AsyncTask<Object?>> createdTasks;

  /// Disposes [task] when the test ends.
  T track<T extends AsyncTask<Object?>>(T task) {
    createdTasks.add(task);
    return task;
  }

  setUp(() => createdTasks = <AsyncTask<Object?>>[]);

  tearDown(() {
    for (final AsyncTask<Object?> task in createdTasks) {
      task.dispose();
    }
  });

  group('ensureLoaded', () {
    for (final (String name, _Source Function() createSource)
        in <(String, _Source Function())>[
          ('FutureTask', _FutureSource.new),
          ('StreamTask', _StreamSource.new),
        ]) {
      group('on a $name', () {
        const TestError failure = TestError('load');

        late TestOwner<int> owner;
        late _Source source;
        late List<Object> reportedErrors;
        late AsyncTask<int> task;

        AsyncTask<int> createTask({bool startBuild = true}) {
          return task = track(
            source.createTask(
              owner,
              onError: (Object error, _) => reportedErrors.add(error),
              startBuild: startBuild,
            ),
          );
        }

        /// Creates a task whose first load has published [data].
        Future<void> createLoadedTask(int data) async {
          createTask();
          await pumpEventQueue();
          source.succeed(data);
          await pumpEventQueue();
          owner.published.clear();
        }

        /// Creates a task whose first load has failed with [failure].
        Future<void> createFailedTask() async {
          createTask();
          await pumpEventQueue();
          source.fail(failure);
          await pumpEventQueue();
          expect(owner.state, isA<AsyncError<int>>());
          owner.published.clear();
          reportedErrors.clear();
        }

        setUp(() {
          owner = TestOwner<int>();
          source = createSource();
          reportedErrors = <Object>[];
        });

        group('with data', () {
          test('returns it without loading again', () async {
            await createLoadedTask(1);

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 1);
            expect(owner.published, isEmpty);
          });

          test('returns it at once while a refresh is running', () async {
            await createLoadedTask(1);
            task.refresh().ignore();
            await pumpEventQueue();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 2);
          });

          test('returns the kept data after a failed refresh', () async {
            await createLoadedTask(1);
            task.refresh().ignore();
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 2);
          });

          test('returns data the owner set itself', () async {
            createTask(startBuild: false);
            owner.state = const AsyncData<int>(5);

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasData(5));
            expect(source.loads, 0);
          });
        });

        group('while loading', () {
          test('waits for the initial build', () async {
            createTask();
            await pumpEventQueue();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 1);
          });

          test('waits for the initial build of a new task', () async {
            // Called before the task's own microtask has started its build.
            owner.state = const AsyncLoading<int>('Please wait');
            final _Outcome<int> outcome = _Outcome<int>(
              createTask().ensureLoaded(),
            );
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 1);
            // A refresh would have replaced the owner's own loading state.
            expect(owner.published, <AsyncState<int>>[const AsyncData<int>(1)]);
          });

          test('gives every caller the result of one load', () async {
            createTask();
            final List<_Outcome<int>> outcomes = <_Outcome<int>>[
              for (int i = 0; i < 3; i++) _Outcome<int>(task.ensureLoaded()),
            ];
            await pumpEventQueue();
            outcomes.add(_Outcome<int>(task.ensureLoaded()));
            source.succeed(1);
            await pumpEventQueue();

            expect(outcomes, everyElement(_hasData(1)));
            expect(source.loads, 1);
          });

          test('keeps captured tokens valid', () async {
            createTask();
            await pumpEventQueue();
            final AsyncTaskToken token = task.token();

            task.ensureLoaded().ignore();
            await pumpEventQueue();

            expect(token.isOutdated, isFalse);
          });
        });

        group('without a load', () {
          test('starts one when the task never started', () async {
            createTask(startBuild: false);
            await pumpEventQueue();
            expect(source.loads, 0);

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 1);
            expect(owner.published, <AsyncState<int>>[
              const AsyncLoading<int>(),
              const AsyncData<int>(1),
            ]);
          });

          test('starts one for a new task without an initial build', () async {
            final _Outcome<int> outcome = _Outcome<int>(
              createTask(startBuild: false).ensureLoaded(),
            );
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(source.loads, 1);
          });

          test('loads again after an error', () async {
            await createFailedTask();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            expect(source.loads, 2);
            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
            expect(owner.published, <AsyncState<int>>[
              const AsyncLoading<int>(),
              const AsyncData<int>(2),
            ]);
          });

          test('loads again after the owner reset the state', () async {
            await createLoadedTask(1);
            owner.state = const AsyncInitial<int>();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
            expect(source.loads, 2);
          });

          test('goes through an overridden refresh', () async {
            final _CountsRefreshes counting = track(
              source.createCountingTask(owner),
            );

            final _Outcome<int> outcome = _Outcome<int>(
              counting.ensureLoaded(),
            );
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasData(1));
            expect(counting.refreshes, 1);
          });
        });

        group('when the load fails', () {
          test('fails with the original error and stack trace', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            final StackTrace stackTrace = StackTrace.current;
            source.fail(failure, stackTrace: stackTrace);
            await pumpEventQueue();

            expect(outcome, _hasError(failure));
            expect('${outcome.stackTrace}', contains('$stackTrace'.trim()));
          });

          test('loads nothing again by itself', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();

            expect(outcome, _hasError(failure));
            expect(source.loads, 1);
            expect(owner.state, isA<AsyncError<int>>());
            expect(reportedErrors, <Object>[failure]);
          });

          test('a failed retry fails with the new error', () async {
            await createFailedTask();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            source.fail(const TestError('retry'));
            await pumpEventQueue();

            expect(outcome, _hasError(const TestError('retry')));
            expect(source.loads, 2);
          });

          test('fails every caller', () async {
            createTask();
            final List<_Outcome<int>> outcomes = <_Outcome<int>>[
              for (int i = 0; i < 3; i++) _Outcome<int>(task.ensureLoaded()),
            ];
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();

            expect(outcomes, everyElement(_hasError(failure)));
            expect(source.loads, 1);
          });

          test('returns data that was published before the failure', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            task.publish(const AsyncData<int>(7));
            source.fail(failure);
            await pumpEventQueue();

            expect(outcome, _hasData(7));
            expect(reportedErrors, <Object>[failure]);
          });

          test('an ignored future reports nothing', () async {
            final List<Object> uncaught = <Object>[];

            await runZonedGuarded(() async {
              createTask();
              // ignore: unawaited_futures
              task.ensureLoaded();
              await pumpEventQueue();
              source.fail(failure);
              await pumpEventQueue();
              // ignore: unawaited_futures
              task.ensureLoaded();
              await pumpEventQueue();
              task.stopBuild();
              await pumpEventQueue();
            }, (Object error, _) => uncaught.add(error));

            expect(uncaught, isEmpty);
          });
        });

        group('when the load is replaced', () {
          test('waits for the rebuild', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.rebuild().ignore();
            await pumpEventQueue();
            source.succeed(1, index: 0);
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('waits for the last of several rebuilds', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            for (int i = 0; i < 3; i++) {
              await pumpEventQueue();
              task.rebuild().ignore();
              expect(outcome, _isPending);
            }
            await pumpEventQueue();
            source.succeed(4);
            await pumpEventQueue();

            expect(outcome, _hasData(4));
          });

          test('waits for a refresh', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.refresh().ignore();
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('never returns data a requested rebuild will replace', () async {
            await createLoadedTask(1);

            // The rebuild starts in a microtask, so the state is still old.
            task.rebuild().ignore();
            expect(owner.state, const AsyncData<int>(1));
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('follows a rebuild requested as the data arrives', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            owner.onPublish = (AsyncState<int> next) {
              if (next == const AsyncData<int>(1)) task.rebuild().ignore();
            };
            source.succeed(1);
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('follows a rebuild requested by another caller', () async {
            createTask();
            await pumpEventQueue();
            final _Outcome<void> first = _Outcome<void>(
              task.ensureLoaded().then((_) => task.rebuild().ignore()),
            );
            final _Outcome<int> second = _Outcome<int>(task.ensureLoaded());

            source.succeed(1);
            await pumpEventQueue();
            expect(first.isDone, isTrue);
            expect(second, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(second, _hasData(2));
          });

          test('ignores the failure of the replaced load', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.rebuild().ignore();
            source.fail(failure);
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('follows a rebuild requested as the load fails', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            owner.onPublish = (AsyncState<int> next) {
              if (next.isError) task.rebuild().ignore();
            };
            source.fail(failure);
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('fails when the replacement fails', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.rebuild().ignore();
            await pumpEventQueue();
            source.fail(failure);
            await pumpEventQueue();

            expect(outcome, _hasError(failure));
            expect(source.loads, 2);
          });

          test('fails when the replacement throws at once', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            source.onBuild = () => throw failure;
            task.rebuild().ignore();
            await pumpEventQueue();

            expect(outcome, _hasError(failure));
          });
        });

        group('when the load is stopped', () {
          test('fails, without a new load', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.stopBuild();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 1);
          });

          test('fails when it is stopped before it starts a load', () async {
            createTask(startBuild: false);
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            task.stopBuild();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 0);
          });

          test('fails when a requested start is stopped', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            task.stopBuild();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 0);
          });

          for (final (String name, void Function() load) in [
            ('startBuild', () => task.startBuild()),
            ('refresh', () => task.refresh().ignore()),
            ('rebuild', () => task.rebuild().ignore()),
          ]) {
            test('follows a $name right after a stop at once', () async {
              createTask(startBuild: false);
              final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

              task.stopBuild();
              load();
              await pumpEventQueue();
              expect(outcome, _isPending);
              expect(source.loads, 1);

              source.succeed(2);
              await pumpEventQueue();
              expect(outcome, _hasData(2));
              expect(source.loads, 1);
            });
          }

          test('loads when called right after it', () async {
            createTask(startBuild: false);
            task.stopBuild();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            source.succeed(2);
            await pumpEventQueue();
            expect(outcome, _hasData(2));
            expect(source.loads, 1);
          });

          test('fails when a requested rebuild is stopped', () async {
            await createLoadedTask(1);
            owner.state = const AsyncInitial<int>();
            task.rebuild().ignore();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            task.stopBuild();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 1);
          });

          test('follows a refresh right after it', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.stopBuild();
            task.refresh().ignore();
            await pumpEventQueue();
            expect(outcome, _isPending);

            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
          });

          test('loads again when called after it', () async {
            createTask();
            await pumpEventQueue();
            task.stopBuild();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(outcome, _hasData(2));
            expect(source.loads, 2);
          });

          test('fails when the task is disposed', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            task.dispose();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 1);
          });

          test('fails when a new task is disposed at once', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            task.dispose();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 0);
          });

          test('fails when it is disposed at once, even with data', () async {
            createTask(startBuild: false);
            owner.state = const AsyncData<int>(1);
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());

            task.dispose();
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
          });

          test('fails after disposal, even with data', () async {
            await createLoadedTask(1);
            task.dispose();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 1);
          });

          test('fails after disposal, not with an earlier error', () async {
            await createFailedTask();
            task.dispose();

            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
          });

          test('fails when the owner drops the loaded data', () async {
            createTask();
            final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();

            owner.onPublish = (AsyncState<int> next) {
              if (next.isData) owner.state = const AsyncInitial<int>();
            };
            source.succeed(1);
            await pumpEventQueue();

            expect(outcome, _hasError(isStateError));
            expect(source.loads, 1);
          });
        });
      });
    }

    group('and initialization', () {
      test('runs onInitialize before anything is loaded', () async {
        final TestOwner<int> owner = TestOwner<int>();
        final ControlledBuilds<int> builds = ControlledBuilds<int>();
        final _CachedTask task = track(
          _CachedTask(
            build: builds.call,
            getState: owner.getState,
            setState: owner.setState,
          ),
        );

        final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();

        expect(outcome, _hasData(100));
        expect(builds.count, 0);
      });

      test('stops when a refresh override loads nothing', () async {
        final TestOwner<int> owner = TestOwner<int>();
        final ControlledBuilds<int> builds = ControlledBuilds<int>();
        final _IdleRefreshTask task = track(
          _IdleRefreshTask(
            build: builds.call,
            getState: owner.getState,
            setState: owner.setState,
          ),
        );

        final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();

        expect(outcome, _hasError(isStateError));
      });
    });

    test('returns null when null was loaded', () async {
      final TestOwner<int?> owner = TestOwner<int?>();
      int loads = 0;
      final FutureTask<int?> task = track(
        FutureTask<int?>(
          build: () async {
            loads++;
            return null;
          },
          getState: owner.getState,
          setState: owner.setState,
        )..startBuild(),
      );

      expect(await task.ensureLoaded(), isNull);
      expect(await task.ensureLoaded(), isNull);
      expect(loads, 1);
    });

    group('with streams', () {
      late TestOwner<int> owner;
      late _StreamSource source;
      late StreamTask<int> task;

      StreamTask<int> createTask([Stream<int> Function()? build]) {
        return task = track(
          StreamTask<int>(
            build: build ?? source._build,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
      }

      setUp(() {
        owner = TestOwner<int>();
        source = _StreamSource();
      });

      test('waits for the first event, not only the subscription', () async {
        createTask();
        await task.refresh();
        expect(source.controllers.single.hasListener, isTrue);

        final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();
        expect(outcome, _isPending);

        source.succeed(1);
        await pumpEventQueue();

        expect(outcome, _hasData(1));
        expect(source.loads, 1);
      });

      test('restarts a stream that is still open after an error', () async {
        createTask();
        await pumpEventQueue();
        source.fail(const TestError('event'));
        await pumpEventQueue();
        expect(source.controllers.single.hasListener, isTrue);

        final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();
        expect(source.loads, 2);
        expect(source.controllers.first.hasListener, isFalse);
        source.succeed(2);
        await pumpEventQueue();

        expect(outcome, _hasData(2));
      });

      test('fails when the stream ends without data', () async {
        createTask();
        final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();

        await source.controllers.single.close();
        await pumpEventQueue();

        expect(outcome, _hasError(isStateError));
        expect(source.loads, 1);
      });

      for (final (String name, Stream<int> Function() build, Matcher matcher)
          in <(String, Stream<int> Function(), Matcher)>[
            ('one value', () => Stream<int>.value(1), _hasData(1)),
            (
              'one error',
              () => Stream<int>.error(const TestError('event')),
              _hasError(const TestError('event')),
            ),
            ('nothing', Stream<int>.empty, _hasError(isStateError)),
            (
              'a value while listening',
              () => Stream<int>.multi(
                (MultiStreamController<int> it) => it.addSync(1),
              ),
              _hasData(1),
            ),
            (
              'an error while listening',
              () => Stream<int>.multi(
                (MultiStreamController<int> it) =>
                    it.addErrorSync(const TestError('event')),
              ),
              _hasError(const TestError('event')),
            ),
            (
              'an error and its end while listening',
              () => Stream<int>.multi((MultiStreamController<int> it) {
                it.addErrorSync(const TestError('event'));
                it.closeSync();
              }),
              _hasError(const TestError('event')),
            ),
          ]) {
        test('completes for a stream of $name', () async {
          createTask(build);

          final _Outcome<int> outcome = _Outcome<int>(task.ensureLoaded());
          await pumpEventQueue();

          expect(outcome, matcher);
        });
      }

      test('loads again when the stream could not be listened to', () async {
        final StreamController<int> used = StreamController<int>();
        used.stream.listen(null);
        Stream<int> stream = used.stream;
        createTask(() => stream);
        final _Outcome<int> first = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();
        expect(first, _hasError(isStateError));

        stream = Stream<int>.value(2);
        final _Outcome<int> second = _Outcome<int>(task.ensureLoaded());
        await pumpEventQueue();

        expect(second, _hasData(2));
      });

      for (final (String name, void Function(_Source) finish)
          in <(String, void Function(_Source))>[
            ('data', (_Source it) => it.succeed(1)),
            ('an error', (_Source it) => it.fail(const TestError('event'))),
          ]) {
        test('ends when the owner throws while $name is stored', () async {
          final List<Object> uncaught = <Object>[];
          late final _Outcome<int> outcome;

          await runZonedGuarded(() async {
            createTask();
            outcome = _Outcome<int>(task.ensureLoaded());
            await pumpEventQueue();
            owner.onPublish = (_) {
              owner.state = const AsyncLoading<int>();
              throw const TestError('owner');
            };
            finish(source);
            await pumpEventQueue();
          }, (Object error, _) => uncaught.add(error));

          expect(outcome, _hasError(isStateError));
          expect(uncaught, <Object>[const TestError('owner')]);
        });
      }
    });

    group('between two tasks', () {
      for (final bool dependentFirst in <bool>[false, true]) {
        for (final (String name, _Source Function() createSource)
            in <(String, _Source Function())>[
              ('FutureTask', _FutureSource.new),
              ('StreamTask', _StreamSource.new),
            ]) {
          final String order = dependentFirst ? 'after' : 'before';

          group('that needs a $name created $order it', () {
            late TestOwner<int> userOwner;
            late TestOwner<String> ordersOwner;
            late _Source source;
            late AsyncTask<int> userTask;
            late FutureTask<String> ordersTask;
            late List<int> fetchedFor;

            setUp(() async {
              userOwner = TestOwner<int>();
              ordersOwner = TestOwner<String>();
              source = createSource();
              fetchedFor = <int>[];

              void createUserTask() {
                userTask = track(source.createTask(userOwner));
              }

              if (!dependentFirst) createUserTask();
              ordersTask = track(
                FutureTask<String>(
                  build: () async {
                    final int user = await userTask.ensureLoaded();
                    fetchedFor.add(user);
                    return 'orders of $user';
                  },
                  getState: ordersOwner.getState,
                  setState: ordersOwner.setState,
                )..startBuild(),
              );
              if (dependentFirst) createUserTask();
              await pumpEventQueue();
            });

            test('loads both when they start together', () async {
              expect(ordersOwner.state, isA<AsyncLoading<String>>());

              source.succeed(1);
              await pumpEventQueue();

              expect(ordersOwner.state, const AsyncData<String>('orders of 1'));
              expect(source.loads, 1);
              expect(fetchedFor, <int>[1]);
            });

            test('shows the failure, and one retry loads both', () async {
              const TestError failure = TestError('user');
              source.fail(failure);
              await pumpEventQueue();

              final AsyncState<String> failed = ordersOwner.state;
              expect(
                failed,
                isA<AsyncError<String>>().having(
                  (AsyncError<String> it) => it.error,
                  'error',
                  failure,
                ),
              );
              expect(source.loads, 1);
              expect(fetchedFor, isEmpty);

              (failed as AsyncError<String>).onRetry!();
              await pumpEventQueue();
              expect(source.loads, 2);
              source.succeed(2);
              await pumpEventQueue();

              expect(userOwner.state, const AsyncData<int>(2));
              expect(ordersOwner.state, const AsyncData<String>('orders of 2'));
              expect(fetchedFor, <int>[2]);
            });

            for (final bool ordersRebuiltFirst in <bool>[false, true]) {
              test(
                'uses the new data when '
                '${ordersRebuiltFirst ? 'it' : 'the other'} is rebuilt first',
                () async {
                  source.succeed(1);
                  await pumpEventQueue();

                  final List<AsyncTask<Object?>> tasks = <AsyncTask<Object?>>[
                    userTask,
                    ordersTask,
                  ];
                  for (final AsyncTask<Object?> task
                      in ordersRebuiltFirst ? tasks.reversed : tasks) {
                    task.rebuild().ignore();
                  }
                  await pumpEventQueue();
                  source.succeed(2);
                  await pumpEventQueue();

                  expect(
                    ordersOwner.state,
                    const AsyncData<String>('orders of 2'),
                  );
                  expect(source.loads, 2);
                  expect(fetchedFor, <int>[1, 2]);
                },
              );
            }

            test('a replaced build never publishes old data', () async {
              userTask.rebuild().ignore();
              ordersTask.rebuild().ignore();
              await pumpEventQueue();
              source.succeed(2);
              await pumpEventQueue();

              expect(
                ordersOwner.published.whereType<AsyncData<String>>(),
                <AsyncData<String>>[const AsyncData<String>('orders of 2')],
              );
            });

            test('stops quietly when both are disposed', () async {
              final List<Object> uncaught = <Object>[];

              await runZonedGuarded(() async {
                userTask.dispose();
                ordersTask.dispose();
                await pumpEventQueue();
              }, (Object error, _) => uncaught.add(error));

              expect(uncaught, isEmpty);
              expect(ordersOwner.state, isA<AsyncLoading<String>>());
            });
          });
        }
      }

      test('a load started in a build belongs only to its own task', () async {
        final TestOwner<int> userOwner = TestOwner<int>();
        final TestOwner<int> ordersOwner = TestOwner<int>();
        final StreamController<int> users = StreamController<int>();
        addTearDown(users.close);
        final StreamTask<int> userTask = track(
          StreamTask<int>(
            build: () => users.stream,
            getState: userOwner.getState,
            setState: userOwner.setState,
          ),
        );
        final FutureTask<int> ordersTask = track(
          FutureTask<int>(
            build: () async => 10 * await userTask.ensureLoaded(),
            getState: ordersOwner.getState,
            setState: ordersOwner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();
        users.add(1);
        await pumpEventQueue();

        // Outdates the build that started the stream, which keeps running.
        await ordersTask.rebuild();
        expect(ordersOwner.state, const AsyncData<int>(10));
        userOwner.onPublish = (_) =>
            ordersTask.publish(const AsyncData<int>(0));
        users.add(2);
        await pumpEventQueue();

        expect(ordersOwner.state, const AsyncData<int>(0));
      });
    });
  });
}
