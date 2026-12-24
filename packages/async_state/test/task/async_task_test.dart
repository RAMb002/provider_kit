import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/controlled_builds.dart';
import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Tests the behavior shared by every [AsyncTask].
///
/// [FutureTask] is the simplest concrete task, so it drives these tests.
/// Behavior specific to [FutureTask] and [StreamTask] is tested in their own
/// files.
void main() {
  late TestOwner<int> owner;
  late ControlledBuilds<int> builds;
  late List<Object> reportedErrors;
  late FutureTask<int> task;
  late List<AsyncTask<Object?>> createdTasks;

  FutureTask<int> createTask({
    Future<int> Function()? build,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
    bool startBuild = true,
  }) {
    task = FutureTask<int>(
      build: build ?? builds.call,
      getState: owner.getState,
      setState: owner.setState,
      onError: onError ?? (Object error, _) => reportedErrors.add(error),
      loadingMessage: loadingMessage,
    );
    if (startBuild) task.startBuild();
    createdTasks.add(task);
    return task;
  }

  /// Whether [signal] has completed, after pending microtasks have run.
  Future<bool> hasCompleted(Future<void> signal) async {
    bool completed = false;
    signal.then((void _) => completed = true);
    await pumpEventQueue();
    return completed;
  }

  /// Creates a task whose initial build has completed with [value].
  Future<void> createLoadedTask(int value) async {
    createTask();
    await pumpEventQueue();
    builds.last.complete(value);
    await pumpEventQueue();
    owner.published.clear();
  }

  setUp(() {
    owner = TestOwner<int>();
    builds = ControlledBuilds<int>();
    reportedErrors = <Object>[];
    createdTasks = <AsyncTask<Object?>>[];
  });

  tearDown(() {
    resetAsyncStateForTesting();
    for (final AsyncTask<Object?> created in createdTasks) {
      created.dispose();
    }
  });

  group('AsyncTask', () {
    group('interface', () {
      test('FutureTask and StreamTask are AsyncTasks', () {
        final FutureTask<int> future = createTask(startBuild: false);
        final StreamTask<int> stream = StreamTask<int>(
          build: Stream<int>.empty,
          getState: owner.getState,
          setState: owner.setState,
        );
        createdTasks.add(stream);

        expect(<AsyncTask<int>>[future, stream], hasLength(2));
      });

      test('can be implemented and used wherever a task is accepted', () async {
        final _FakeTask<int> fake = _FakeTask<int>();
        final List<AsyncTask<int>> tasks = <AsyncTask<int>>[
          fake,
          createTask(startBuild: false),
        ];

        final List<Future<void>> refreshes = <Future<void>>[
          for (final AsyncTask<int> task in tasks) task.refresh(),
        ];
        builds.last.complete(1);
        await Future.wait(refreshes);

        for (final AsyncTask<int> task in tasks) {
          task.dispose();
        }

        expect(fake.refreshCount, 1);
        expect(fake.isDisposed, isTrue);
      });

      group('as AsyncOperations', () {
        late AsyncOperations operations;

        setUp(() async {
          await createLoadedTask(1);
          operations = task;
        });

        test('refresh reloads the data', () async {
          final Future<void> refresh = operations.refresh();
          await pumpEventQueue();
          builds.last.complete(2);
          await refresh;

          expect(owner.published, <AsyncData<int>>[const AsyncData<int>(2)]);
        });

        test('rebuild reloads from a loading state', () async {
          final Future<void> rebuild = operations.rebuild();
          await pumpEventQueue();
          builds.last.complete(2);
          await rebuild;

          expect(owner.published, <AsyncState<int>>[
            const AsyncLoading<int>(),
            const AsyncData<int>(2),
          ]);
        });

        test('invalidate replaces the running build', () async {
          final Future<void> refresh = operations.refresh();
          final Future<void> invalidate = operations.invalidate();
          await pumpEventQueue();
          builds.calls[1].complete(2);
          builds.last.complete(3);
          await Future.wait(<Future<void>>[refresh, invalidate]);

          expect(builds.count, 3);
          expect(owner.published, <AsyncData<int>>[const AsyncData<int>(3)]);
        });

        test('startBuild loads again after stopBuild', () async {
          operations
            ..stopBuild()
            ..startBuild();
          await pumpEventQueue();
          builds.last.complete(2);
          await pumpEventQueue();

          expect(owner.published, <AsyncData<int>>[const AsyncData<int>(2)]);
        });

        test('stopBuild ignores the running build', () async {
          final Future<void> refresh = operations.refresh();
          await pumpEventQueue();
          operations.stopBuild();
          await refresh;
          builds.last.complete(2);
          await pumpEventQueue();

          expect(owner.published, isEmpty);
        });
      });
    });

    group('activation', () {
      test(
        'starts the initial build automatically after construction',
        () async {
          createTask();

          expect(builds.count, 0);
          expect(owner.published, isEmpty);

          await Future<void>.microtask(() {});

          expect(builds.count, 1);
          expect(owner.published, <AsyncLoading<int>>[
            const AsyncLoading<int>(),
          ]);
        },
      );

      test('does not start automatically when disabled', () async {
        createTask(startBuild: false);
        await pumpEventQueue();

        expect(builds.count, 0);
        expect(owner.published, isEmpty);

        final Future<void> refresh = task.refresh();
        builds.last.complete(1);
        await refresh;

        expect(owner.state, const AsyncData<int>(1));
      });

      test('a task disposed before activation never builds', () async {
        createTask();
        task.dispose();
        await pumpEventQueue();

        expect(builds.count, 0);
        expect(owner.published, isEmpty);
      });

      test('a rebuild requested before activation runs one build', () async {
        createTask();
        final Future<void> rebuild = task.rebuild();
        await pumpEventQueue();

        expect(builds.count, 1);

        builds.last.complete(1);
        await rebuild;

        expect(owner.state, const AsyncData<int>(1));
      });

      test('is not disposed after construction', () {
        createTask();

        expect(task.isDisposed, isFalse);
      });
    });

    group('state transitions', () {
      test('Initial -> Loading -> Data', () async {
        createTask(loadingMessage: 'Loading movies');
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, <AsyncState<int>>[
          const AsyncLoading<int>('Loading movies'),
          const AsyncData<int>(1),
        ]);
      });

      test('Initial -> Loading -> Error', () async {
        final TestError error = const TestError('initial');
        final StackTrace stackTrace = StackTrace.current;

        createTask();
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);
        await pumpEventQueue();

        expect(owner.published, hasLength(2));
        expect(owner.published.first, const AsyncLoading<int>());

        final AsyncError<int> state = owner.state as AsyncError<int>;
        expect(state.error, error);
        expect(state.stackTrace, stackTrace);
        expect(state.errorInfo, ErrorInfo(message: error.toString()));
        expect(state.onRetry, isNotNull);
        expect(reportedErrors, <TestError>[error]);
      });

      test('publishes AsyncLoading with the loading message', () async {
        createTask(loadingMessage: 'Loading products.');
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[
          const AsyncLoading<int>('Loading products.'),
        ]);
      });
    });

    group('preparing a build', () {
      test('keeps an AsyncLoading the owner already set', () async {
        owner.state = const AsyncLoading<int>('custom');

        createTask(loadingMessage: 'default');
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(1)]);
      });

      test('keeps existing data during the initial build', () async {
        owner.state = const AsyncData<int>(0);

        createTask();
        await pumpEventQueue();

        expect(owner.published, isEmpty);

        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(1)]);
      });

      test('replaces an AsyncError the owner set with AsyncLoading', () async {
        owner.state = AsyncError<int>(const TestError('old'), StackTrace.empty);

        createTask();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[const AsyncLoading<int>()]);
      });

      test(
        'skips the build when the owner disposes the task on AsyncLoading',
        () async {
          owner.onPublish = (AsyncState<int> next) {
            if (next is AsyncLoading<int>) task.dispose();
          };

          createTask();
          await pumpEventQueue();

          expect(owner.published, <AsyncLoading<int>>[
            const AsyncLoading<int>(),
          ]);
          expect(builds.count, 0);
        },
      );

      test(
        'a rebuild requested by the owner on AsyncLoading replaces the build',
        () async {
          bool rebuilt = false;
          owner.onPublish = (AsyncState<int> next) {
            if (next is AsyncLoading<int> && !rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          };

          createTask();
          await pumpEventQueue();

          expect(builds.count, 1);

          builds.last.complete(1);
          await pumpEventQueue();

          expect(owner.state, const AsyncData<int>(1));
        },
      );

      test('does not republish an equal AsyncLoading', () async {
        owner.state = const AsyncLoading<int>();

        createTask(startBuild: false);
        task.rebuild().ignore();
        await pumpEventQueue();

        expect(owner.published, isEmpty);
        expect(builds.count, 1);
      });
    });

    group('refresh', () {
      test('keeps existing data and publishes only the new data', () async {
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        expect(builds.count, 2);
        expect(owner.published, isEmpty);

        builds.last.complete(2);
        await refresh;

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(2)]);
      });

      test('publishes AsyncLoading when there is no data', () async {
        createTask(startBuild: false);

        task.refresh().ignore();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[const AsyncLoading<int>()]);
      });

      test('replaces an owner AsyncLoading with the default one', () async {
        createTask(startBuild: false, loadingMessage: 'Default.');
        owner.state = const AsyncLoading<int>('Custom.');

        task.refresh().ignore();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[
          const AsyncLoading<int>('Default.'),
        ]);
      });

      test('a failure keeps existing data and propagates the error', () async {
        await createLoadedTask(1);
        final TestError error = const TestError('refresh');
        final StackTrace stackTrace = StackTrace.current;

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);

        await expectLater(
          refresh,
          throwsA(
            isA<TestError>().having((TestError e) => e.name, 'name', 'refresh'),
          ),
        );
        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
        expect(reportedErrors, <TestError>[error]);
      });

      test('propagates the original stack trace', () async {
        await createLoadedTask(1);
        final StackTrace stackTrace = StackTrace.current;

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        builds.last.completeError(const TestError('x'), stackTrace);

        StackTrace? received;
        try {
          await refresh;
        } catch (_, s) {
          received = s;
        }

        expect(received, stackTrace);
      });

      test(
        'from AsyncError shows loading then publishes the new error',
        () async {
          createTask();
          await pumpEventQueue();
          builds.last.completeError(const TestError('first'));
          await pumpEventQueue();
          owner.published.clear();

          final Future<void> refresh = task.refresh();
          await pumpEventQueue();

          expect(owner.published, <AsyncLoading<int>>[
            const AsyncLoading<int>(),
          ]);

          builds.last.completeError(const TestError('second'));
          await expectLater(refresh, throwsA(isA<TestError>()));

          expect(owner.published, hasLength(2));
          expect(
            (owner.state as AsyncError<int>).error,
            const TestError('second'),
          );
        },
      );

      test('joins a running build instead of starting another', () async {
        createTask();
        await pumpEventQueue();

        final Future<void> first = task.refresh();
        final Future<void> second = task.refresh();
        await pumpEventQueue();

        expect(builds.count, 1);

        builds.last.complete(1);
        await Future.wait(<Future<void>>[first, second]);

        expect(owner.state, const AsyncData<int>(1));
      });

      test('reads owner state changes made outside the task', () async {
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();

        // For example, a mutation publishes data directly.
        owner.state = const AsyncData<int>(5);
        owner.published.clear();

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        expect(owner.published, isEmpty);

        builds.last.complete(6);
        await refresh;

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(6)]);
      });

      test('an override can show loading before refreshing', () async {
        task = _ForcedLoadingTask(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        )..startBuild();
        createdTasks.add(task);
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();
        owner.published.clear();

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[const AsyncLoading<int>()]);

        builds.last.complete(2);
        await refresh;

        expect(owner.published, <AsyncState<int>>[
          const AsyncLoading<int>(),
          const AsyncData<int>(2),
        ]);
      });

      test('does nothing after disposal', () async {
        await createLoadedTask(1);
        task.dispose();

        await task.refresh();

        expect(builds.count, 1);
      });
    });

    group('retry', () {
      test('AsyncError.onRetry refreshes and can recover', () async {
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();

        (owner.state as AsyncError<int>).onRetry!();
        await pumpEventQueue();

        expect(builds.count, 2);
        expect(owner.state, const AsyncLoading<int>());

        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
      });

      test('a failed retry is absorbed', () async {
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();

        (owner.state as AsyncError<int>).onRetry!();
        await pumpEventQueue();
        builds.last.completeError(const TestError('retry'));
        await pumpEventQueue();

        expect(
          (owner.state as AsyncError<int>).error,
          const TestError('retry'),
        );
      });

      test('error states from the same task share an equal onRetry', () async {
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();
        final AsyncError<int> first = owner.state as AsyncError<int>;

        task.refresh().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('second'));
        await pumpEventQueue();

        expect((owner.state as AsyncError<int>).onRetry, first.onRetry);
      });

      test('onRetry goes through an overridden refresh', () async {
        final _ForcedLoadingTask forced = _ForcedLoadingTask(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        )..startBuild();
        task = forced;
        createdTasks.add(task);
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();

        (owner.state as AsyncError<int>).onRetry!();
        await pumpEventQueue();

        expect(forced.refreshCalls, 1);
        expect(builds.count, 2);
      });

      test('onRetry does nothing after disposal', () async {
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('initial'));
        await pumpEventQueue();

        task.dispose();
        (owner.state as AsyncError<int>).onRetry!();
        await pumpEventQueue();

        expect(builds.count, 1);
      });
    });

    group('rebuild', () {
      test('clears data and builds with the latest inputs', () async {
        String query = 'a';
        final List<String> queries = <String>[];

        createTask(
          build: () {
            queries.add(query);
            return builds();
          },
        );
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();
        owner.published.clear();

        query = 'b';
        final Future<void> rebuild = task.rebuild();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[const AsyncLoading<int>()]);

        builds.last.complete(2);
        await rebuild;

        expect(queries, <String>['a', 'b']);
        expect(owner.published, <AsyncState<int>>[
          const AsyncLoading<int>(),
          const AsyncData<int>(2),
        ]);
      });

      test('replaces a staged AsyncLoading with the default one', () async {
        await createLoadedTask(1);
        owner.state = const AsyncLoading<int>('stage', 0.5);

        task.rebuild().ignore();
        await pumpEventQueue();

        expect(owner.published, <AsyncLoading<int>>[const AsyncLoading<int>()]);
      });

      test('coalesces requests made before the rebuild starts', () async {
        await createLoadedTask(1);

        final Future<void> first = task.rebuild();
        final Future<void> second = task.rebuild();
        final Future<void> third = task.rebuild();
        await pumpEventQueue();

        expect(builds.count, 2);

        builds.last.complete(2);
        await Future.wait(<Future<void>>[first, second, third]);

        expect(owner.state, const AsyncData<int>(2));
      });

      test('a failure propagates with its original stack trace', () async {
        await createLoadedTask(1);
        final StackTrace stackTrace = StackTrace.current;

        final Future<void> rebuild = task.rebuild();
        await pumpEventQueue();
        builds.last.completeError(const TestError('rebuild'), stackTrace);

        StackTrace? received;
        await rebuild.catchError((Object _, StackTrace s) => received = s);

        expect(received, stackTrace);
        expect(owner.published.first, const AsyncLoading<int>());
        expect(owner.state, isA<AsyncError<int>>());
      });

      test('does nothing after disposal', () async {
        await createLoadedTask(1);
        task.dispose();

        await task.rebuild();
        await pumpEventQueue();

        expect(builds.count, 1);
      });
    });

    group('overlapping builds', () {
      test('ignores the result of a replaced build', () async {
        createTask();
        await pumpEventQueue();
        final Completer<int> initial = builds.last;

        task.rebuild().ignore();
        await pumpEventQueue();
        final Completer<int> replacement = builds.last;

        replacement.complete(2);
        await pumpEventQueue();
        initial.complete(1);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(2));
        expect(owner.published.whereType<AsyncData<int>>(), <AsyncData<int>>[
          const AsyncData<int>(2),
        ]);
      });

      test('ignores the error of a replaced build', () async {
        createTask();
        await pumpEventQueue();
        final Completer<int> initial = builds.last;

        task.rebuild().ignore();
        await pumpEventQueue();

        initial.completeError(const TestError('stale'));
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
        expect(reportedErrors, isEmpty);
      });

      test('a waiter follows the replacement build', () async {
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        final Completer<int> replaced = builds.last;

        bool completed = false;
        refresh.then((_) => completed = true).ignore();

        task.rebuild().ignore();
        await pumpEventQueue();
        replaced.completeError(const TestError('obsolete'));
        await pumpEventQueue();

        expect(completed, isFalse);

        builds.last.complete(3);
        await refresh;

        expect(owner.state, const AsyncData<int>(3));
      });

      test('a waiter receives the failure of the replacement', () async {
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        task.rebuild().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('replacement'));

        await expectLater(refresh, throwsA(const TestError('replacement')));
      });

      test('a rebuild requested by onError supersedes the failure', () async {
        bool rebuilt = false;
        createTask(
          onError: (_, _) {
            if (!rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          },
        );
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        builds.last.completeError(const TestError('refresh'));
        await pumpEventQueue();

        builds.last.complete(2);
        await refresh;

        expect(owner.state, const AsyncData<int>(2));
      });
    });

    group('stopBuild', () {
      test('ignores the running build and keeps the state', () async {
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        task.stopBuild();
        await refresh;

        builds.last.complete(2);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
      });

      test('ignores an error from the stopped build', () async {
        createTask();
        await pumpEventQueue();

        task.stopBuild();
        builds.last.completeError(const TestError('stopped'));
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
        expect(reportedErrors, isEmpty);
      });

      test('prevents a pending rebuild from starting', () async {
        await createLoadedTask(1);

        final Future<void> rebuild = task.rebuild();
        task.stopBuild();
        await rebuild;
        await pumpEventQueue();

        expect(builds.count, 1);
        expect(owner.published, isEmpty);
      });

      test('a later refresh starts a new build', () async {
        await createLoadedTask(1);
        task.stopBuild();

        final Future<void> refresh = task.refresh();
        builds.last.complete(2);
        await refresh;

        expect(builds.count, 2);
        expect(owner.state, const AsyncData<int>(2));
      });

      test('does nothing after disposal', () async {
        await createLoadedTask(1);
        task.dispose();

        expect(task.stopBuild, returnsNormally);
        expect(owner.published, isEmpty);
      });
    });

    group('error handling', () {
      test(
        'publishes AsyncError before calling onError for the same failure',
        () async {
          final List<String> events = <String>[];
          const TestError error = TestError('build');

          owner.onPublish = (AsyncState<int> next) =>
              events.add('published ${next.runtimeType}');
          createTask(
            onError: (Object error, _) => events.add('onError $error'),
          );
          await pumpEventQueue();
          events.clear();

          builds.last.completeError(error);
          await pumpEventQueue();

          expect(events, <String>[
            'published AsyncError<int>',
            'onError $error',
          ]);
          expect((owner.state as AsyncError<int>).error, same(error));
        },
      );

      test('calls onError when a failure keeps the data', () async {
        await createLoadedTask(1);

        task.refresh().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('refresh'));
        await pumpEventQueue();

        expect(reportedErrors, <TestError>[const TestError('refresh')]);
        expect(owner.published, isEmpty);
      });

      test('passes the original error and stack trace to onError', () async {
        const TestError error = TestError('build');
        final StackTrace stackTrace = StackTrace.current;
        final List<Object> received = <Object>[];

        createTask(
          onError: (Object error, StackTrace stackTrace) =>
              received.addAll(<Object>[error, stackTrace]),
        );
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);
        await pumpEventQueue();

        expect(received, <Matcher>[same(error), same(stackTrace)]);
      });

      test('onError is called after the error policy is applied', () async {
        AsyncState<int>? stateInCallback;

        createTask(onError: (_, _) => stateInCallback = owner.state);
        await pumpEventQueue();
        builds.last.completeError(const TestError('x'));
        await pumpEventQueue();

        expect(stateInCallback, isA<AsyncError<int>>());
      });

      test('publish in onError applies while the build is current', () async {
        createTask(onError: (_, _) => task.publish(const AsyncData<int>(0)));
        await pumpEventQueue();
        builds.last.completeError(const TestError('x'));
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(0));
      });

      test(
        'publish in onError is ignored once the build is outdated',
        () async {
          bool rebuilt = false;
          owner.onPublish = (AsyncState<int> next) {
            if (next is AsyncError<int> && !rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          };

          createTask(
            onError: (Object error, _) {
              reportedErrors.add(error);
              task.publish(const AsyncData<int>(99));
            },
          );
          await pumpEventQueue();
          builds.last.completeError(const TestError('x'));
          await pumpEventQueue();

          expect(reportedErrors, <TestError>[const TestError('x')]);
          expect(owner.published, isNot(contains(const AsyncData<int>(99))));
          expect(owner.state, const AsyncLoading<int>());
        },
      );

      test('reports a throwing onError without changing the state', () async {
        final List<Object> zoneErrors = <Object>[];
        final TestError callbackError = const TestError('callback');

        await runZonedGuarded(() async {
          createTask(onError: (_, _) => throw callbackError);
          await pumpEventQueue();
          builds.last.completeError(const TestError('build'));
          await pumpEventQueue();
        }, (Object e, _) => zoneErrors.add(e));

        expect(owner.state, isA<AsyncError<int>>());
        expect(zoneErrors, <TestError>[callbackError]);
      });

      test('works without onError', () async {
        task = FutureTask<int>(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        )..startBuild();
        createdTasks.add(task);
        await pumpEventQueue();
        builds.last.completeError(const TestError('build'));
        await pumpEventQueue();

        expect(owner.state, isA<AsyncError<int>>());
      });

      test(
        'skips onError when the owner disposes the task on AsyncError',
        () async {
          owner.onPublish = (AsyncState<int> next) {
            if (next is AsyncError<int>) task.dispose();
          };
          createTask();
          await pumpEventQueue();

          final Future<void> refresh = task.refresh();
          builds.last.completeError(const TestError('build'));

          await expectLater(refresh, completes);
          expect(owner.state, isA<AsyncError<int>>());
          expect(reportedErrors, isEmpty);
        },
      );

      test(
        'a rebuild started by the owner on AsyncError absorbs the failure',
        () async {
          bool rebuilt = false;
          owner.onPublish = (AsyncState<int> next) {
            if (next is AsyncError<int> && !rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          };
          createTask();
          await pumpEventQueue();

          final Future<void> refresh = task.refresh();
          builds.last.completeError(const TestError('build'));
          await pumpEventQueue();

          expect(reportedErrors, <TestError>[const TestError('build')]);

          builds.last.complete(1);
          await refresh;

          expect(owner.state, const AsyncData<int>(1));
        },
      );
    });

    group('error information', () {
      test('uses the configured ErrorInfoMapper', () async {
        const ErrorInfo info = ErrorInfo(message: 'mapped', code: 'code');

        configureAsyncState(errorInfoMapper: (_, _) => info);
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('x'));
        await pumpEventQueue();

        expect((owner.state as AsyncError<int>).errorInfo, info);
      });

      test('falls back and reports when the mapper throws', () async {
        final List<Object> zoneErrors = <Object>[];
        final TestError mapperError = const TestError('mapper');
        final TestError error = const TestError('build');

        await runZonedGuarded(() async {
          configureAsyncState(errorInfoMapper: (_, _) => throw mapperError);
          createTask();
          await pumpEventQueue();
          builds.last.completeError(error);
          await pumpEventQueue();
        }, (Object e, _) => zoneErrors.add(e));

        expect(
          (owner.state as AsyncError<int>).errorInfo,
          ErrorInfo(message: error.toString()),
        );
        expect(zoneErrors, <TestError>[mapperError]);
      });
    });

    group('publish', () {
      test('cached data is published, then replaced by the result', () async {
        final Completer<int> cache = Completer<int>();

        createTask(
          build: () async {
            final int cached = await cache.future;
            task.publish(AsyncData<int>(cached));
            return builds();
          },
        );
        await pumpEventQueue();
        cache.complete(0);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(0));

        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, <AsyncState<int>>[
          const AsyncLoading<int>(),
          const AsyncData<int>(0),
          const AsyncData<int>(1),
        ]);
      });

      test('a remote failure keeps the published cached data', () async {
        createTask(
          build: () async {
            task.publish(const AsyncData<int>(0));
            return builds();
          },
        );
        await pumpEventQueue();
        builds.last.completeError(const TestError('remote'));
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(0));
        expect(reportedErrors, <TestError>[const TestError('remote')]);
      });

      test('an explicit AsyncError overrides data preservation', () async {
        final StackTrace stackTrace = StackTrace.current;

        createTask(
          build: () async {
            task.publish(const AsyncData<int>(0));
            try {
              return await builds();
            } catch (error, stackTrace) {
              task.publish(AsyncError<int>(error, stackTrace));
              rethrow;
            }
          },
        );
        await pumpEventQueue();
        builds.last.completeError(const TestError('remote'), stackTrace);
        await pumpEventQueue();

        expect(
          (owner.state as AsyncError<int>).error,
          const TestError('remote'),
        );
      });

      test('ignores states published by a replaced build', () async {
        final Completer<int> cache = Completer<int>();
        int call = 0;

        createTask(
          build: () async {
            if (++call == 1) task.publish(AsyncData<int>(await cache.future));
            return builds();
          },
        );
        await pumpEventQueue();

        task.rebuild().ignore();
        await pumpEventQueue();
        cache.complete(99);
        await pumpEventQueue();

        expect(owner.published, isNot(contains(const AsyncData<int>(99))));
        expect(owner.state, const AsyncLoading<int>());
      });

      test('ignores states published by a stopped build', () async {
        final Completer<int> cache = Completer<int>();

        createTask(
          build: () async {
            task.publish(AsyncData<int>(await cache.future));
            return builds();
          },
        );
        await pumpEventQueue();

        task.stopBuild();
        cache.complete(99);
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
      });

      test(
        'ignores states published by work the outdated build scheduled',
        () async {
          final Completer<void> timerFired = Completer<void>();

          createTask(
            build: () {
              Timer(Duration.zero, () {
                task.publish(const AsyncData<int>(99));
                timerFired.complete();
              });
              return builds();
            },
          );
          await pumpEventQueue(times: 1);

          task.stopBuild();
          await timerFired.future;

          expect(owner.published, isNot(contains(const AsyncData<int>(99))));
        },
      );

      test('a refresh that joins the build keeps its publications', () async {
        final Completer<int> cache = Completer<int>();

        createTask(
          build: () async {
            task.publish(AsyncData<int>(await cache.future));
            return builds();
          },
        );
        await pumpEventQueue();

        task.refresh().ignore();
        cache.complete(5);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(5));
      });

      test('publishes directly outside a build', () async {
        await createLoadedTask(1);

        task.publish(const AsyncData<int>(2));

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(2)]);
      });

      test('publishes directly from the build of another task', () async {
        createTask(startBuild: false);
        final TestOwner<int> otherOwner = TestOwner<int>();
        final FutureTask<int> other = FutureTask<int>(
          build: () async {
            task.publish(const AsyncData<int>(7));
            return 0;
          },
          getState: otherOwner.getState,
          setState: otherOwner.setState,
        )..startBuild();
        addTearDown(other.dispose);

        await pumpEventQueue();

        expect(owner.published, <AsyncData<int>>[const AsyncData<int>(7)]);
      });

      test('owner callbacks do not inherit the build', () async {
        createTask();
        await pumpEventQueue();

        // Publishing from an owner listener of a build that is later replaced.
        owner.onPublish = (AsyncState<int> next) {
          if (next is AsyncData<int> && next.data == 1) {
            task.rebuild().ignore();
            task.publish(const AsyncData<int>(2));
          }
        };
        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, contains(const AsyncData<int>(2)));
      });

      test('does not affect the running build', () async {
        createTask();
        await pumpEventQueue();
        final AsyncTaskToken token = task.token();

        task.publish(const AsyncData<int>(0));
        builds.last.complete(1);
        await pumpEventQueue();

        expect(token.isOutdated, isFalse);
        expect(owner.published, <AsyncState<int>>[
          const AsyncLoading<int>(),
          const AsyncData<int>(0),
          const AsyncData<int>(1),
        ]);
      });

      test('does nothing after disposal', () async {
        await createLoadedTask(1);
        task.dispose();

        task.publish(const AsyncData<int>(2));

        expect(owner.published, isEmpty);
      });
    });

    group('token', () {
      test('stays current until the task moves on', () async {
        await createLoadedTask(1);

        final AsyncTaskToken token = task.token();

        expect(token.isOutdated, isFalse);
      });

      test('stays current when a build completes', () async {
        createTask();
        await pumpEventQueue();
        final AsyncTaskToken token = task.token();

        builds.last.complete(1);
        await pumpEventQueue();

        expect(token.isOutdated, isFalse);
      });

      test(
        'becomes outdated after every call that reloads or stops the task',
        () async {
          await createLoadedTask(1);

          final AsyncTaskToken beforeRefresh = task.token();
          task.refresh().ignore();
          expect(beforeRefresh.isOutdated, isTrue);

          final AsyncTaskToken beforeRebuild = task.token();
          task.rebuild().ignore();
          expect(beforeRebuild.isOutdated, isTrue);

          final AsyncTaskToken beforeInvalidate = task.token();
          task.invalidate().ignore();
          expect(beforeInvalidate.isOutdated, isTrue);

          final AsyncTaskToken beforeStop = task.token();
          task.stopBuild();
          expect(beforeStop.isOutdated, isTrue);

          final AsyncTaskToken beforeDispose = task.token();
          task.dispose();
          expect(beforeDispose.isOutdated, isTrue);
        },
      );

      test('a token captured after disposal is outdated', () {
        createTask();
        task.dispose();

        final AsyncTaskToken token = task.token();

        expect(token.isOutdated, isTrue);
      });

      test(
        'a token captured in build is outdated after a joining refresh',
        () async {
          final Completer<int> cache = Completer<int>();
          late AsyncTaskToken token;

          createTask(
            build: () async {
              token = task.token();
              await cache.future;
              return builds();
            },
          );
          await pumpEventQueue();

          task.refresh().ignore();

          expect(token.isOutdated, isTrue);
        },
      );
    });

    group('whenOutdated', () {
      /// Creates a task whose build captures [whenOutdated] before waiting
      /// for its controlled result.
      List<Future<void>> createSignallingTask() {
        final List<Future<void>> signals = <Future<void>>[];

        createTask(
          build: () {
            signals.add(task.whenOutdated);
            return builds();
          },
        );

        return signals;
      }

      test('throws a StateError outside build', () {
        createTask(startBuild: false);

        expect(
          () => task.whenOutdated,
          throwsA(
            isA<StateError>().having(
              (StateError error) => error.message,
              'message',
              contains('Use token()'),
            ),
          ),
        );
      });

      test('throws a StateError in owner callbacks', () async {
        Object? thrown;
        owner.onPublish = (AsyncState<int> next) {
          try {
            task.whenOutdated.ignore();
          } on StateError catch (error) {
            thrown = error;
          }
        };

        createTask();
        await pumpEventQueue();

        expect(thrown, isA<StateError>());
      });

      test('stays pending while the build is current', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        expect(await hasCompleted(signals.single), isFalse);
      });

      test('stays pending after the build completes', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        builds.last.complete(1);
        await pumpEventQueue();

        expect(await hasCompleted(signals.single), isFalse);
      });

      test('completes when a rebuild replaces the build', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        task.rebuild().ignore();

        expect(await hasCompleted(signals.first), isTrue);
      });

      test('completes when the build is stopped', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        task.stopBuild();

        expect(await hasCompleted(signals.single), isTrue);
      });

      test('completes when the task is disposed', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        task.dispose();

        expect(await hasCompleted(signals.single), isTrue);
      });

      test('does not complete when a refresh joins the build', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        task.refresh().ignore();

        expect(await hasCompleted(signals.single), isFalse);
      });

      test('gives each build its own signal', () async {
        final List<Future<void>> signals = createSignallingTask();
        await pumpEventQueue();

        task.rebuild().ignore();
        await pumpEventQueue();

        expect(signals, hasLength(2));
        expect(await hasCompleted(signals.first), isTrue);
        expect(await hasCompleted(signals.last), isFalse);
      });

      test(
        'read after an await in an outdated build completes right away',
        () async {
          final Completer<void> delay = Completer<void>();
          late Future<void> signal;

          createTask(
            build: () async {
              await delay.future;
              signal = task.whenOutdated;
              return builds();
            },
          );
          await pumpEventQueue();

          task.stopBuild();
          delay.complete();
          await pumpEventQueue();

          expect(await hasCompleted(signal), isTrue);
        },
      );
    });

    group('dispose', () {
      test('marks the task as disposed', () {
        createTask();

        task.dispose();

        expect(task.isDisposed, isTrue);
      });

      test('ignores the result of a running build', () async {
        createTask();
        await pumpEventQueue();
        owner.published.clear();

        task.dispose();
        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, isEmpty);
        expect(task.isDisposed, isTrue);
      });

      test('releases callers waiting for a running build', () async {
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();

        task.dispose();

        await expectLater(refresh, completes);
      });

      test('releases a rebuild requested before activation', () async {
        createTask();
        final Future<void> rebuild = task.rebuild();

        task.dispose();

        await expectLater(rebuild, completes);
        expect(builds.count, 0);
      });

      test('ignores later failures', () async {
        createTask();
        await pumpEventQueue();

        task.dispose();
        builds.last.completeError(const TestError('late'));
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
        expect(reportedErrors, isEmpty);
      });

      test('is idempotent', () {
        createTask();

        task.dispose();
        task.dispose();

        expect(task.isDisposed, isTrue);
      });
    });
  });
}

/// A task that shows [AsyncLoading] before every refresh.
final class _ForcedLoadingTask extends FutureTask<int> {
  _ForcedLoadingTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  int refreshCalls = 0;

  @override
  Future<void> refresh() {
    refreshCalls++;
    publish(const AsyncLoading<int>());
    return super.refresh();
  }
}

/// A minimal [AsyncTask] implementation, as a test double would be.
final class _FakeTask<T> implements AsyncTask<T> {
  int refreshCount = 0;

  @override
  bool isDisposed = false;

  @override
  AsyncState<T> get state => AsyncInitial<T>();

  @override
  void onInitialize() {}

  @override
  void startBuild() {}

  @override
  Future<void> refresh() async => refreshCount++;

  @override
  Future<void> rebuild() async {}

  @override
  Future<T> ensureLoaded() => throw UnimplementedError();

  @override
  Future<void> invalidate() async {}

  @override
  void stopBuild() {}

  @override
  void publish(AsyncState<T> next) {}

  @override
  Future<void> get whenOutdated => throw UnimplementedError();

  @override
  AsyncTaskToken token() => throw UnimplementedError();

  @override
  void dispose() => isDisposed = true;
}
