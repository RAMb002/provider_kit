import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/controlled_builds.dart';
import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Tests behavior specific to [FutureTask].
///
/// Behavior shared by every task is tested in `async_task_test.dart`.
void main() {
  late TestOwner<int> owner;
  late List<Object> reportedErrors;
  late List<AsyncTask<Object?>> createdTasks;

  T track<T extends AsyncTask<Object?>>(T task) {
    createdTasks.add(task);
    return task;
  }

  setUp(() {
    owner = TestOwner<int>();
    reportedErrors = [];
    createdTasks = [];
  });

  tearDown(() {
    for (final AsyncTask<Object?> task in createdTasks) {
      task.dispose();
    }
  });

  group('FutureTask', () {
    group('build callback', () {
      test('is called for every build', () async {
        final ControlledBuilds<int> builds = ControlledBuilds<int>();
        final FutureTask<int> task = track(
          FutureTask<int>(
            build: builds.call,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();
        builds.last.complete(1);
        await pumpEventQueue();

        final Future<void> refresh = task.refresh();
        builds.last.complete(2);
        await refresh;

        expect(builds.count, 2);
        expect(owner.state, const AsyncData<int>(2));
      });

      test('reads the latest inputs on each build', () async {
        int page = 1;
        final FutureTask<int> task = track(
          FutureTask<int>(
            build: () async => page * 10,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        page = 2;
        await task.rebuild();

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(10),
          const AsyncLoading<int>(),
          const AsyncData<int>(20),
        ]);
      });
    });

    group('overridden build', () {
      test('is used instead of a callback', () async {
        track(
          _ProductsTask(
            categoryId: 3,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(30));
      });

      test('can use subclass fields in the initial build', () async {
        final List<String> events = <String>[];

        track(
          _RecordingTask(
            events: events,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(events, ['constructed', 'build']);
        expect(owner.state, const AsyncData<int>(42));
      });

      test('can publish cached data before returning the result', () async {
        final Completer<int> remote = Completer<int>();

        track(
          _CachedTask(
            cached: 1,
            remote: () => remote.future,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));

        remote.complete(2);
        await pumpEventQueue();

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(1),
          const AsyncData<int>(2),
        ]);
      });

      test('ignores cached data published by a replaced build', () async {
        final Completer<int> remote = Completer<int>();
        final _CachedTask task = track(
          _CachedTask(
            cached: 1,
            remote: () => remote.future,
            cacheDelay: true,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue(times: 1);

        task.invalidate();
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test('can delegate to the build callback through super', () async {
        track(
          _DelegatingTask(
            build: () async => 5,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(6));
      });
    });

    group('missing build', () {
      test('publishes AsyncError with an UnimplementedError', () async {
        track(
          FutureTask<int>(
            getState: owner.getState,
            setState: owner.setState,
            onError: (Object error, _) => reportedErrors.add(error),
          )..startBuild(),
        );
        await pumpEventQueue();

        final AsyncError<int> state = owner.state as AsyncError<int>;
        expect(
          state.error,
          isA<UnimplementedError>().having(
            (UnimplementedError error) => error.message,
            'message',
            'FutureTask<int> has no build: pass `build` to the constructor '
                'or override the build method.',
          ),
        );
        expect(reportedErrors, [same(state.error)]);
      });

      test('fails a requested refresh', () async {
        final FutureTask<int> task = track(
          FutureTask<int>(getState: owner.getState, setState: owner.setState),
        );

        await expectLater(task.refresh(), throwsUnimplementedError);
      });
    });

    group('results', () {
      test('publishes the result as AsyncData', () async {
        track(
          FutureTask<int>(
            build: () async => 1,
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(1),
        ]);
      });

      test('publishes a synchronously completed future', () async {
        track(
          FutureTask<int>(
            build: () => Future<int>.value(1),
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
      });

      test('publishes an empty collection as AsyncData', () async {
        final TestOwner<List<int>> listOwner = TestOwner<List<int>>();
        track(
          FutureTask<List<int>>(
            build: () async => [],
            getState: listOwner.getState,
            setState: listOwner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(listOwner.state.isData, isTrue);
        expect(listOwner.state.data, isEmpty);
      });

      test('publishes a null result as AsyncData for nullable types', () async {
        final TestOwner<int?> nullableOwner = TestOwner<int?>();
        track(
          FutureTask<int?>(
            build: () async => null,
            getState: nullableOwner.getState,
            setState: nullableOwner.setState,
          )..startBuild(),
        );
        await pumpEventQueue();

        expect(nullableOwner.state, const AsyncData<int?>(null));
      });
    });

    group('failures', () {
      test(
        'a future that completes with an error becomes AsyncError',
        () async {
          const TestError error = TestError('async');
          final StackTrace stackTrace = StackTrace.current;

          track(
            FutureTask<int>(
              build: () => Future<int>.error(error, stackTrace),
              getState: owner.getState,
              setState: owner.setState,
            )..startBuild(),
          );
          await pumpEventQueue();

          final AsyncError<int> state = owner.state as AsyncError<int>;
          expect(state.error, same(error));
          expect(state.stackTrace, same(stackTrace));
        },
      );

      test('a synchronous throw from build becomes AsyncError', () async {
        const TestError error = TestError('sync');

        track(
          FutureTask<int>(
            build: () => throw error,
            getState: owner.getState,
            setState: owner.setState,
            onError: (Object error, _) => reportedErrors.add(error),
          )..startBuild(),
        );
        await pumpEventQueue();

        expect((owner.state as AsyncError<int>).error, same(error));
        expect(reportedErrors, [same(error)]);
      });

      test('a synchronous throw fails a requested refresh', () async {
        final FutureTask<int> task = track(
          FutureTask<int>(
            build: () => throw const TestError('sync'),
            getState: owner.getState,
            setState: owner.setState,
          ),
        );

        await expectLater(task.refresh(), throwsA(const TestError('sync')));
      });
    });
  });
}

/// A reusable task that loads the products of one category.
final class _ProductsTask extends FutureTask<int> {
  _ProductsTask({
    required this.categoryId,
    required super.getState,
    required super.setState,
  });

  final int categoryId;

  @override
  Future<int> build() async => categoryId * 10;
}

/// Publishes cached data, then returns the remote result.
final class _CachedTask extends FutureTask<int> {
  _CachedTask({
    required this.cached,
    required this.remote,
    required super.getState,
    required super.setState,
    this.cacheDelay = false,
  });

  final int cached;
  final Future<int> Function() remote;

  /// Whether reading the cache takes an event-loop turn.
  final bool cacheDelay;

  @override
  Future<int> build() async {
    if (cacheDelay) await Future<void>.delayed(Duration.zero);

    publish(AsyncData<int>(cached));

    return remote();
  }
}

/// Adjusts the result of the build callback.
final class _DelegatingTask extends FutureTask<int> {
  _DelegatingTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  Future<int> build() async => await super.build() + 1;
}

/// Records whether its constructor body ran before its first build.
final class _RecordingTask extends FutureTask<int> {
  _RecordingTask({
    required this._events,
    required super.getState,
    required super.setState,
  }) {
    _events.add('constructed');
  }

  final List<String> _events;

  @override
  Future<int> build() async {
    _events.add('build');
    return 42;
  }
}
