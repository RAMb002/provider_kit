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
    bool startInitialBuild = true,
  }) {
    task = FutureTask<int>(
      build: build ?? builds.call,
      getState: owner.getState,
      setState: owner.setState,
      onError: onError ?? (error, _) => reportedErrors.add(error),
      loadingMessage: loadingMessage,
      startInitialBuild: startInitialBuild,
    );
    createdTasks.add(task);
    return task;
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
    reportedErrors = [];
    createdTasks = [];
  });

  tearDown(() {
    resetAsyncStateForTesting();
    for (final created in createdTasks) {
      created.dispose();
    }
  });

  group('AsyncTask', () {
    group('interface', () {
      test('FutureTask and StreamTask are AsyncTasks', () {
        final future = createTask(startInitialBuild: false);
        final stream = StreamTask<int>(
          build: Stream<int>.empty,
          getState: owner.getState,
          setState: owner.setState,
          startInitialBuild: false,
        );
        createdTasks.add(stream);

        expect(<AsyncTask<int>>[future, stream], hasLength(2));
      });

      test('can be implemented and used wherever a task is accepted', () async {
        final fake = _FakeTask<int>();
        final tasks = <AsyncTask<int>>[
          fake,
          createTask(startInitialBuild: false),
        ];

        final refreshes = [for (final task in tasks) task.refresh()];
        builds.last.complete(1);
        await Future.wait(refreshes);

        for (final task in tasks) {
          task.dispose();
        }

        expect(fake.refreshCount, 1);
        expect(fake.isDisposed, isTrue);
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
          expect(owner.published, [const AsyncLoading<int>()]);
        },
      );

      test('does not start automatically when disabled', () async {
        createTask(startInitialBuild: false);
        await pumpEventQueue();

        expect(builds.count, 0);
        expect(owner.published, isEmpty);

        final refresh = task.refresh();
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
        final rebuild = task.rebuild();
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

        expect(owner.published, [
          const AsyncLoading<int>('Loading movies'),
          const AsyncData<int>(1),
        ]);
      });

      test('Initial -> Loading -> Error', () async {
        final error = const TestError('initial');
        final stackTrace = StackTrace.current;

        createTask();
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);
        await pumpEventQueue();

        expect(owner.published, hasLength(2));
        expect(owner.published.first, const AsyncLoading<int>());

        final state = owner.state as AsyncError<int>;
        expect(state.error, error);
        expect(state.stackTrace, stackTrace);
        expect(state.errorInfo, ErrorInfo(message: error.toString()));
        expect(state.onRetry, isNotNull);
        expect(reportedErrors, [error]);
      });

      test('publishes AsyncLoading with the loading message', () async {
        createTask(loadingMessage: 'Loading products.');
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>('Loading products.')]);
      });
    });

    group('preparing a build', () {
      test('keeps an AsyncLoading the owner already set', () async {
        owner.state = const AsyncLoading<int>('custom');

        createTask(loadingMessage: 'default');
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, [const AsyncData<int>(1)]);
      });

      test('keeps existing data during the initial build', () async {
        owner.state = const AsyncData<int>(0);

        createTask();
        await pumpEventQueue();

        expect(owner.published, isEmpty);

        builds.last.complete(1);
        await pumpEventQueue();

        expect(owner.published, [const AsyncData<int>(1)]);
      });

      test('replaces an AsyncError the owner set with AsyncLoading', () async {
        owner.state = AsyncError<int>(const TestError('old'), StackTrace.empty);

        createTask();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test(
        'skips the build when the owner disposes the task on AsyncLoading',
        () async {
          owner.onPublish = (next) {
            if (next is AsyncLoading<int>) task.dispose();
          };

          createTask();
          await pumpEventQueue();

          expect(owner.published, [const AsyncLoading<int>()]);
          expect(builds.count, 0);
        },
      );

      test(
        'a rebuild requested by the owner on AsyncLoading replaces the build',
        () async {
          var rebuilt = false;
          owner.onPublish = (next) {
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

        createTask(startInitialBuild: false);
        task.rebuild().ignore();
        await pumpEventQueue();

        expect(owner.published, isEmpty);
        expect(builds.count, 1);
      });
    });

    group('refresh', () {
      test('keeps existing data and publishes only the new data', () async {
        await createLoadedTask(1);

        final refresh = task.refresh();
        await pumpEventQueue();

        expect(builds.count, 2);
        expect(owner.published, isEmpty);

        builds.last.complete(2);
        await refresh;

        expect(owner.published, [const AsyncData<int>(2)]);
      });

      test('publishes AsyncLoading when there is no data', () async {
        createTask(startInitialBuild: false);

        task.refresh().ignore();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test('replaces an owner AsyncLoading with the default one', () async {
        createTask(startInitialBuild: false, loadingMessage: 'Default.');
        owner.state = const AsyncLoading<int>('Custom.');

        task.refresh().ignore();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>('Default.')]);
      });

      test('a failure keeps existing data and propagates the error', () async {
        await createLoadedTask(1);
        final error = const TestError('refresh');
        final stackTrace = StackTrace.current;

        final refresh = task.refresh();
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);

        await expectLater(
          refresh,
          throwsA(isA<TestError>().having((e) => e.name, 'name', 'refresh')),
        );
        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
        expect(reportedErrors, [error]);
      });

      test('propagates the original stack trace', () async {
        await createLoadedTask(1);
        final stackTrace = StackTrace.current;

        final refresh = task.refresh();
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

          final refresh = task.refresh();
          await pumpEventQueue();

          expect(owner.published, [const AsyncLoading<int>()]);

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

        final first = task.refresh();
        final second = task.refresh();
        await pumpEventQueue();

        expect(builds.count, 1);

        builds.last.complete(1);
        await Future.wait([first, second]);

        expect(owner.state, const AsyncData<int>(1));
      });

      test('joins a running build instead of starting another', () async {
        createTask();
        await pumpEventQueue();

        final first = task.refresh();
        final second = task.refresh();
        await pumpEventQueue();

        expect(builds.count, 1);

        builds.last.complete(1);
        await Future.wait([first, second]);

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

        final refresh = task.refresh();
        await pumpEventQueue();

        expect(owner.published, isEmpty);

        builds.last.complete(6);
        await refresh;

        expect(owner.published, [const AsyncData<int>(6)]);
      });

      test('an override can show loading before refreshing', () async {
        task = _ForcedLoadingTask(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        );
        createdTasks.add(task);
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();
        owner.published.clear();

        final refresh = task.refresh();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);

        builds.last.complete(2);
        await refresh;

        expect(owner.published, [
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
        final first = owner.state as AsyncError<int>;

        task.refresh().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('second'));
        await pumpEventQueue();

        expect((owner.state as AsyncError<int>).onRetry, first.onRetry);
      });

      test('onRetry goes through an overridden refresh', () async {
        final forced = _ForcedLoadingTask(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        );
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
        var query = 'a';
        final queries = <String>[];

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
        final rebuild = task.rebuild();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);

        builds.last.complete(2);
        await rebuild;

        expect(queries, ['a', 'b']);
        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(2),
        ]);
      });

      test('replaces a staged AsyncLoading with the default one', () async {
        await createLoadedTask(1);
        owner.state = const AsyncLoading<int>('stage', 0.5);

        task.rebuild().ignore();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test('coalesces requests made before the rebuild starts', () async {
        await createLoadedTask(1);

        final first = task.rebuild();
        final second = task.rebuild();
        final third = task.rebuild();
        await pumpEventQueue();

        expect(builds.count, 2);

        builds.last.complete(2);
        await Future.wait([first, second, third]);

        expect(owner.state, const AsyncData<int>(2));
      });

      test('a failure propagates with its original stack trace', () async {
        await createLoadedTask(1);
        final stackTrace = StackTrace.current;

        final rebuild = task.rebuild();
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
        final initial = builds.last;

        task.rebuild().ignore();
        await pumpEventQueue();
        final replacement = builds.last;

        replacement.complete(2);
        await pumpEventQueue();
        initial.complete(1);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(2));
        expect(owner.published.whereType<AsyncData<int>>(), [
          const AsyncData<int>(2),
        ]);
      });

      test('ignores the error of a replaced build', () async {
        createTask();
        await pumpEventQueue();
        final initial = builds.last;

        task.rebuild().ignore();
        await pumpEventQueue();

        initial.completeError(const TestError('stale'));
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
        expect(reportedErrors, isEmpty);
      });

      test('a waiter follows the replacement build', () async {
        await createLoadedTask(1);

        final refresh = task.refresh();
        await pumpEventQueue();
        final replaced = builds.last;

        var completed = false;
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

        final refresh = task.refresh();
        await pumpEventQueue();

        task.rebuild().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('replacement'));

        await expectLater(refresh, throwsA(const TestError('replacement')));
      });

      test('a rebuild requested by onError supersedes the failure', () async {
        var rebuilt = false;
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

        final refresh = task.refresh();
        await pumpEventQueue();
        builds.last.completeError(const TestError('refresh'));
        await pumpEventQueue();

        builds.last.complete(2);
        await refresh;

        expect(owner.state, const AsyncData<int>(2));
      });
    });

    group('invalidate', () {
      test('ignores the running build and keeps the state', () async {
        await createLoadedTask(1);

        final refresh = task.refresh();
        await pumpEventQueue();

        task.invalidate();
        await refresh;

        builds.last.complete(2);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
      });

      test('ignores an error from the invalidated build', () async {
        createTask();
        await pumpEventQueue();

        task.invalidate();
        builds.last.completeError(const TestError('invalidated'));
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
        expect(reportedErrors, isEmpty);
      });

      test('prevents a pending rebuild from starting', () async {
        await createLoadedTask(1);

        final rebuild = task.rebuild();
        task.invalidate();
        await rebuild;
        await pumpEventQueue();

        expect(builds.count, 1);
        expect(owner.published, isEmpty);
      });

      test('a later refresh starts a new build', () async {
        await createLoadedTask(1);
        task.invalidate();

        final refresh = task.refresh();
        builds.last.complete(2);
        await refresh;

        expect(builds.count, 2);
        expect(owner.state, const AsyncData<int>(2));
      });

      test('does nothing after disposal', () async {
        await createLoadedTask(1);
        task.dispose();

        expect(task.invalidate, returnsNormally);
        expect(owner.published, isEmpty);
      });
    });

    group('error handling', () {
      test(
        'publishes AsyncError before calling onError for the same failure',
        () async {
          final events = <String>[];
          const error = TestError('build');

          owner.onPublish = (next) =>
              events.add('published ${next.runtimeType}');
          createTask(onError: (error, _) => events.add('onError $error'));
          await pumpEventQueue();
          events.clear();

          builds.last.completeError(error);
          await pumpEventQueue();

          expect(events, ['published AsyncError<int>', 'onError $error']);
          expect((owner.state as AsyncError<int>).error, same(error));
        },
      );

      test('calls onError when a failure keeps the data', () async {
        await createLoadedTask(1);

        task.refresh().ignore();
        await pumpEventQueue();
        builds.last.completeError(const TestError('refresh'));
        await pumpEventQueue();

        expect(reportedErrors, [const TestError('refresh')]);
        expect(owner.published, isEmpty);
      });

      test('passes the original error and stack trace to onError', () async {
        const error = TestError('build');
        final stackTrace = StackTrace.current;
        final received = <Object>[];

        createTask(
          onError: (error, stackTrace) => received.addAll([error, stackTrace]),
        );
        await pumpEventQueue();
        builds.last.completeError(error, stackTrace);
        await pumpEventQueue();

        expect(received, [same(error), same(stackTrace)]);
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
          var rebuilt = false;
          owner.onPublish = (next) {
            if (next is AsyncError<int> && !rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          };

          createTask(
            onError: (error, _) {
              reportedErrors.add(error);
              task.publish(const AsyncData<int>(99));
            },
          );
          await pumpEventQueue();
          builds.last.completeError(const TestError('x'));
          await pumpEventQueue();

          expect(reportedErrors, [const TestError('x')]);
          expect(owner.published, isNot(contains(const AsyncData<int>(99))));
          expect(owner.state, const AsyncLoading<int>());
        },
      );

      test('reports a throwing onError without changing the state', () async {
        final zoneErrors = <Object>[];
        final callbackError = const TestError('callback');

        await runZonedGuarded(() async {
          createTask(onError: (_, _) => throw callbackError);
          await pumpEventQueue();
          builds.last.completeError(const TestError('build'));
          await pumpEventQueue();
        }, (e, _) => zoneErrors.add(e));

        expect(owner.state, isA<AsyncError<int>>());
        expect(zoneErrors, [callbackError]);
      });

      test('works without onError', () async {
        task = FutureTask<int>(
          build: builds.call,
          getState: owner.getState,
          setState: owner.setState,
        );
        createdTasks.add(task);
        await pumpEventQueue();
        builds.last.completeError(const TestError('build'));
        await pumpEventQueue();

        expect(owner.state, isA<AsyncError<int>>());
      });

      test(
        'skips onError when the owner disposes the task on AsyncError',
        () async {
          owner.onPublish = (next) {
            if (next is AsyncError<int>) task.dispose();
          };
          createTask();
          await pumpEventQueue();

          final refresh = task.refresh();
          builds.last.completeError(const TestError('build'));

          await expectLater(refresh, completes);
          expect(owner.state, isA<AsyncError<int>>());
          expect(reportedErrors, isEmpty);
        },
      );

      test(
        'a rebuild started by the owner on AsyncError absorbs the failure',
        () async {
          var rebuilt = false;
          owner.onPublish = (next) {
            if (next is AsyncError<int> && !rebuilt) {
              rebuilt = true;
              task.rebuild().ignore();
            }
          };
          createTask();
          await pumpEventQueue();

          final refresh = task.refresh();
          builds.last.completeError(const TestError('build'));
          await pumpEventQueue();

          expect(reportedErrors, [const TestError('build')]);

          builds.last.complete(1);
          await refresh;

          expect(owner.state, const AsyncData<int>(1));
        },
      );
    });

    group('error information', () {
      test('uses the configured ErrorInfoMapper', () async {
        const info = ErrorInfo(message: 'mapped', code: 'code');

        configureAsyncState(errorInfoMapper: (_, _) => info);
        createTask();
        await pumpEventQueue();
        builds.last.completeError(const TestError('x'));
        await pumpEventQueue();

        expect((owner.state as AsyncError<int>).errorInfo, info);
      });

      test('falls back and reports when the mapper throws', () async {
        final zoneErrors = <Object>[];
        final mapperError = const TestError('mapper');
        final error = const TestError('build');

        await runZonedGuarded(() async {
          configureAsyncState(errorInfoMapper: (_, _) => throw mapperError);
          createTask();
          await pumpEventQueue();
          builds.last.completeError(error);
          await pumpEventQueue();
        }, (e, _) => zoneErrors.add(e));

        expect(
          (owner.state as AsyncError<int>).errorInfo,
          ErrorInfo(message: error.toString()),
        );
        expect(zoneErrors, [mapperError]);
      });
    });

    group('publish', () {
      test('cached data is published, then replaced by the result', () async {
        final cache = Completer<int>();

        createTask(
          build: () async {
            final cached = await cache.future;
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

        expect(owner.published, [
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
        expect(reportedErrors, [const TestError('remote')]);
      });

      test('an explicit AsyncError overrides data preservation', () async {
        final stackTrace = StackTrace.current;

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
        final cache = Completer<int>();
        var call = 0;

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

      test('ignores states published by an invalidated build', () async {
        final cache = Completer<int>();

        createTask(
          build: () async {
            task.publish(AsyncData<int>(await cache.future));
            return builds();
          },
        );
        await pumpEventQueue();

        task.invalidate();
        cache.complete(99);
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
      });

      test(
        'ignores states published by work the outdated build scheduled',
        () async {
          final timerFired = Completer<void>();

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

          task.invalidate();
          await timerFired.future;

          expect(owner.published, isNot(contains(const AsyncData<int>(99))));
        },
      );

      test('a refresh that joins the build keeps its publications', () async {
        final cache = Completer<int>();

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

        expect(owner.published, [const AsyncData<int>(2)]);
      });

      test('publishes directly from the build of another task', () async {
        createTask(startInitialBuild: false);
        final otherOwner = TestOwner<int>();
        final other = FutureTask<int>(
          build: () async {
            task.publish(const AsyncData<int>(7));
            return 0;
          },
          getState: otherOwner.getState,
          setState: otherOwner.setState,
        );
        addTearDown(other.dispose);

        await pumpEventQueue();

        expect(owner.published, [const AsyncData<int>(7)]);
      });

      test('owner callbacks do not inherit the build', () async {
        createTask();
        await pumpEventQueue();

        // Publishing from an owner listener of a build that is later replaced.
        owner.onPublish = (next) {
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
        final isStale = task.checkStaleness();

        task.publish(const AsyncData<int>(0));
        builds.last.complete(1);
        await pumpEventQueue();

        expect(isStale(), isFalse);
        expect(owner.published, [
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

    group('checkStaleness', () {
      test('stays current until the generation changes', () async {
        await createLoadedTask(1);

        final isStale = task.checkStaleness();

        expect(isStale(), isFalse);
      });

      test('stays current when a build completes', () async {
        createTask();
        await pumpEventQueue();
        final isStale = task.checkStaleness();

        builds.last.complete(1);
        await pumpEventQueue();

        expect(isStale(), isFalse);
      });

      test(
        'becomes stale after refresh, rebuild, invalidate and dispose',
        () async {
          await createLoadedTask(1);

          final beforeRefresh = task.checkStaleness();
          task.refresh().ignore();
          expect(beforeRefresh(), isTrue);

          final beforeRebuild = task.checkStaleness();
          task.rebuild().ignore();
          expect(beforeRebuild(), isTrue);

          final beforeInvalidate = task.checkStaleness();
          task.invalidate();
          expect(beforeInvalidate(), isTrue);

          final beforeDispose = task.checkStaleness();
          task.dispose();
          expect(beforeDispose(), isTrue);
        },
      );
    });

    group('publish', () {
      test('cached data is published, then replaced by the result', () async {
        final cache = Completer<int>();

        createTask(
          build: () async {
            final cached = await cache.future;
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

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(0),
          const AsyncData<int>(1),
        ]);
      });

      test(
        'a check captured in build is stale after a joining refresh',
        () async {
          final cache = Completer<int>();
          late bool Function() isStale;

          createTask(
            build: () async {
              isStale = task.checkStaleness();
              await cache.future;
              return builds();
            },
          );
          await pumpEventQueue();

          task.refresh().ignore();

          expect(isStale(), isTrue);
        },
      );
    });

    group('disposal', () {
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

      test('a check captured after disposal is stale', () {
        createTask();
        task.dispose();

        expect(task.checkStaleness()(), isTrue);
      });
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

        final refresh = task.refresh();
        await pumpEventQueue();

        task.dispose();

        await expectLater(refresh, completes);
      });

      test('releases a rebuild requested before activation', () async {
        createTask();
        final rebuild = task.rebuild();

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
  Future<void> refresh() async => refreshCount++;

  @override
  Future<void> rebuild() async {}

  @override
  void invalidate() {}

  @override
  void publish(AsyncState<T> next) {}

  @override
  bool Function() checkStaleness() =>
      () => isDisposed;

  @override
  void dispose() => isDisposed = true;
}
