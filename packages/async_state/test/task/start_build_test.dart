import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Counts the builds of a task, which the test finishes manually.
///
/// It lets the shared scenarios run on both kinds of task.
sealed class _Source {
  int builds = 0;

  void succeed(int data);

  void fail(Object error);

  AsyncTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  });
}

final class _FutureSource extends _Source {
  late Completer<int> _load;

  @override
  void succeed(int data) => _load.complete(data);

  @override
  void fail(Object error) => _load.completeError(error);

  @override
  FutureTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  }) {
    return FutureTask<int>(
      build: () {
        builds++;
        _load = Completer<int>();
        return _load.future;
      },
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
      loadingMessage: loadingMessage,
    );
  }
}

final class _StreamSource extends _Source {
  late StreamController<int> _events;

  @override
  void succeed(int data) => _events.add(data);

  @override
  void fail(Object error) => _events.addError(error);

  @override
  StreamTask<int> createTask(
    TestOwner<int> owner, {
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  }) {
    return StreamTask<int>(
      build: () {
        builds++;
        _events = StreamController<int>();
        return _events.stream;
      },
      getState: owner.getState,
      setState: owner.setState,
      onError: onError,
      loadingMessage: loadingMessage,
    );
  }
}

/// Starts itself before its constructor has finished.
final class _SelfStartingTask extends FutureTask<int> {
  _SelfStartingTask({required super.getState, required super.setState}) {
    startBuild();
    _value = 7;
  }

  late final int _value;

  @override
  Future<int> build() async => _value;
}

/// A state holder as the documentation shows it.
final class _Counter {
  _Counter(this._load) {
    countTask.startBuild();
    _isConstructed = true;
  }

  final Future<int> Function() _load;

  bool _isConstructed = false;

  AsyncState<int> state = const AsyncLoading<int>();

  late final FutureTask<int> countTask = FutureTask<int>(
    build: () {
      expect(_isConstructed, isTrue);
      return _load();
    },
    getState: () => state,
    setState: (next) => state = next,
  );
}

final class _RefreshCountingTask extends FutureTask<int> {
  _RefreshCountingTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  int refreshes = 0;

  @override
  Future<void> refresh() {
    refreshes++;
    return super.refresh();
  }
}

void main() {
  group('startBuild', () {
    for (final (String name, _Source Function() createSource) in [
      ('FutureTask', _FutureSource.new),
      ('StreamTask', _StreamSource.new),
    ]) {
      group('on a $name', () {
        late TestOwner<int> owner;
        late _Source source;
        late List<Object> errors;
        late AsyncTask<int> task;

        void createTask({
          AsyncState<int> initialState = const AsyncInitial<int>(),
          String? loadingMessage,
        }) {
          owner = TestOwner<int>(initialState);
          source = createSource();
          errors = <Object>[];
          task = source.createTask(
            owner,
            onError: (error, _) => errors.add(error),
            loadingMessage: loadingMessage,
          );
          addTearDown(task.dispose);
        }

        setUp(createTask);

        test('is needed: a new task loads nothing by itself', () async {
          await pumpEventQueue();

          expect(source.builds, 0);
          expect(owner.published, isEmpty);
        });

        test('starts the first build in a microtask', () async {
          task.startBuild();

          expect(source.builds, 0);
          expect(owner.published, isEmpty);

          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, [const AsyncLoading<int>()]);

          source.succeed(1);
          await pumpEventQueue();

          expect(owner.state, const AsyncData<int>(1));
        });

        test('starts a task that was created earlier', () async {
          await pumpEventQueue();

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
        });

        test('shows the loading message of the task', () async {
          createTask(loadingMessage: 'Loading');

          task.startBuild();
          await pumpEventQueue();

          expect(owner.published, [const AsyncLoading<int>('Loading')]);
        });

        test('keeps a loading state that the owner started with', () async {
          createTask(initialState: const AsyncLoading<int>('Starting'));

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);
        });

        test('keeps data that the owner started with, and loads', () async {
          createTask(initialState: const AsyncData<int>(1));

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);

          source.succeed(2);
          await pumpEventQueue();

          expect(owner.published, [const AsyncData<int>(2)]);
        });

        test('publishes and reports a failure, and leaves nothing '
            'uncaught', () async {
          task.startBuild();
          await pumpEventQueue();
          source.fail(const TestError('load'));
          await pumpEventQueue();

          expect(owner.state, isA<AsyncError<int>>());
          expect(errors, [const TestError('load')]);
        });

        test('starts one build when called several times', () async {
          task
            ..startBuild()
            ..startBuild();
          await pumpEventQueue();
          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
        });

        test('does nothing after the first build succeeded', () async {
          task.startBuild();
          await pumpEventQueue();
          source.succeed(1);
          await pumpEventQueue();
          owner.published.clear();

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);
        });

        test('does nothing after the first build failed', () async {
          task.startBuild();
          await pumpEventQueue();
          source.fail(const TestError('load'));
          await pumpEventQueue();
          owner.published.clear();

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);

          task.refresh().ignore();
          await pumpEventQueue();

          expect(source.builds, 2);
        });

        final Map<String, void Function()> loads = {
          'refresh': () => task.refresh().ignore(),
          'rebuild': () => task.rebuild().ignore(),
          'ensureLoaded': () => task.ensureLoaded().ignore(),
        };

        for (final MapEntry(key: String load, value: call) in loads.entries) {
          test('starts one build together with a later $load', () async {
            task.startBuild();
            call();
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(source.builds, 1);
            expect(owner.state, const AsyncData<int>(1));
          });

          test('starts one build together with an earlier $load', () async {
            call();
            task.startBuild();
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            expect(source.builds, 1);
            expect(owner.state, const AsyncData<int>(1));
          });

          test('does nothing after $load has loaded', () async {
            call();
            await pumpEventQueue();
            source.succeed(1);
            await pumpEventQueue();

            task.startBuild();
            await pumpEventQueue();

            expect(source.builds, 1);
          });

          test('on a task created earlier, starts one build together with '
              '$load', () async {
            await pumpEventQueue();

            task.startBuild();
            call();
            await pumpEventQueue();

            expect(source.builds, 1);
          });
        }

        test('lets ensureLoaded wait for the build that it starts', () async {
          task.startBuild();
          final Future<int> data = task.ensureLoaded();
          await pumpEventQueue();
          source.succeed(5);

          expect(await data, 5);
          expect(source.builds, 1);
        });

        test('keeps the loading state of the owner when ensureLoaded is '
            'called right after it', () async {
          createTask(initialState: const AsyncLoading<int>('Starting'));
          await pumpEventQueue();

          task
            ..startBuild()
            ..ensureLoaded().ignore();
          await pumpEventQueue();

          expect(source.builds, 1);
          expect(owner.published, isEmpty);
        });

        test('is cancelled by stopBuild, and can then start again', () async {
          task
            ..startBuild()
            ..stopBuild();
          await pumpEventQueue();

          expect(source.builds, 0);
          expect(owner.published, isEmpty);

          task.startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
        });

        test('starts one build when called again right after it was '
            'cancelled', () async {
          task
            ..startBuild()
            ..stopBuild()
            ..startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
        });

        test('starts the build when a rebuild was cancelled first', () async {
          task
            ..rebuild().ignore()
            ..stopBuild()
            ..startBuild();
          await pumpEventQueue();

          expect(source.builds, 1);
        });

        group('after stopBuild', () {
          /// Loads [data], then stops the task.
          Future<void> stopWithData(int data) async {
            task.startBuild();
            await pumpEventQueue();
            source.succeed(data);
            await pumpEventQueue();

            task.stopBuild();
            await pumpEventQueue();
            owner.published.clear();
          }

          test('loads again, and keeps the data meanwhile', () async {
            await stopWithData(1);

            task.startBuild();
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.published, isEmpty);

            source.succeed(2);
            await pumpEventQueue();

            expect(owner.published, [const AsyncData<int>(2)]);
          });

          test('starts one build when called several times', () async {
            await stopWithData(1);

            task
              ..startBuild()
              ..startBuild();
            await pumpEventQueue();
            task.startBuild();
            await pumpEventQueue();

            expect(source.builds, 2);
          });

          test('starts a new build when the stopped one was running', () async {
            task.startBuild();
            await pumpEventQueue();

            task
              ..stopBuild()
              ..startBuild();
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(source.builds, 2);
            expect(owner.state, const AsyncData<int>(2));
          });

          test('shows loading in place of an error', () async {
            task.startBuild();
            await pumpEventQueue();
            source.fail(const TestError('load'));
            await pumpEventQueue();
            task.stopBuild();
            owner.published.clear();

            task.startBuild();
            await pumpEventQueue();
            source.succeed(2);
            await pumpEventQueue();

            expect(owner.published, [
              const AsyncLoading<int>(),
              const AsyncData<int>(2),
            ]);
          });

          test('keeps the data when the new build fails', () async {
            await stopWithData(1);

            task.startBuild();
            await pumpEventQueue();
            source.fail(const TestError('load'));
            await pumpEventQueue();

            expect(owner.published, isEmpty);
            expect(errors, [const TestError('load')]);
          });

          test('can stop and start again any number of times', () async {
            await stopWithData(1);
            task.startBuild();
            await pumpEventQueue();
            await stopWithData(2);

            task.startBuild();
            await pumpEventQueue();
            source.succeed(3);
            await pumpEventQueue();

            expect(source.builds, 3);
            expect(owner.state, const AsyncData<int>(3));
          });

          final Map<String, void Function()> loads = {
            'refresh': () => task.refresh().ignore(),
            'rebuild': () => task.rebuild().ignore(),
          };

          for (final MapEntry(key: String load, value: call) in loads.entries) {
            test('does nothing when $load loads again first', () async {
              await stopWithData(1);
              call();
              await pumpEventQueue();
              source.succeed(2);
              await pumpEventQueue();

              task.startBuild();
              await pumpEventQueue();

              expect(source.builds, 2);
            });
          }

          test('does nothing after the task is disposed', () async {
            await stopWithData(1);

            task
              ..startBuild()
              ..dispose();
            await pumpEventQueue();

            expect(source.builds, 1);
          });

          test('lets a waiting ensureLoaded follow the new build', () async {
            task.startBuild();
            final Future<int> data = task.ensureLoaded();
            await pumpEventQueue();

            task
              ..stopBuild()
              ..startBuild();
            await pumpEventQueue();
            source.succeed(2);

            expect(await data, 2);
            expect(source.builds, 2);
          });
        });

        test('starts nothing when the task is disposed first', () async {
          task
            ..startBuild()
            ..dispose();
          await pumpEventQueue();

          expect(source.builds, 0);
          expect(owner.published, isEmpty);
        });

        test('has no effect after dispose', () async {
          task
            ..dispose()
            ..startBuild();
          await pumpEventQueue();

          expect(source.builds, 0);
          expect(owner.published, isEmpty);
        });

        test('makes earlier tokens outdated', () async {
          final AsyncTaskToken token = task.token();

          task.startBuild();
          await pumpEventQueue();

          expect(token.isOutdated, isTrue);
        });
      });
    }

    test('waits for the constructor of a task that calls it', () async {
      final TestOwner<int> owner = TestOwner<int>();
      final _SelfStartingTask task = _SelfStartingTask(
        getState: owner.getState,
        setState: owner.setState,
      );
      addTearDown(task.dispose);
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(7));
    });

    test('waits for the constructor of an owner that calls it', () async {
      final _Counter counter = _Counter(() async => 3);
      addTearDown(counter.countTask.dispose);
      await pumpEventQueue();

      expect(counter.state, const AsyncData<int>(3));
    });

    test('is not a refresh', () async {
      final TestOwner<int> owner = TestOwner<int>();
      final _RefreshCountingTask task = _RefreshCountingTask(
        build: () async => 1,
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(1));
      expect(task.refreshes, 0);
    });

    test('resumes a stream that stopBuild paused', () async {
      final TestOwner<int> owner = TestOwner<int>();
      final StreamController<int> events = StreamController<int>.broadcast();
      addTearDown(events.close);
      final StreamTask<int> task = StreamTask<int>(
        build: () => events.stream,
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();
      events.add(1);
      await pumpEventQueue();

      task.stopBuild();
      expect(events.hasListener, isFalse);
      events.add(2);
      await pumpEventQueue();
      expect(owner.state, const AsyncData<int>(1));

      task.startBuild();
      await pumpEventQueue();
      expect(events.hasListener, isTrue);
      expect(owner.state, const AsyncData<int>(1));
      events.add(3);
      await pumpEventQueue();

      expect(owner.published, [
        const AsyncLoading<int>(),
        const AsyncData<int>(1),
        const AsyncData<int>(3),
      ]);
    });

    test('waits until the paused stream is cancelled', () async {
      final Completer<void> cancellation = Completer<void>();
      final TestOwner<int> owner = TestOwner<int>();
      int builds = 0;
      final StreamTask<int> task = StreamTask<int>(
        build: () {
          builds++;
          return StreamController<int>(onCancel: () => cancellation.future)
              .stream;
        },
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();

      task
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();
      expect(builds, 1);

      cancellation.complete();
      await pumpEventQueue();
      expect(builds, 2);
    });

    test('opens a stream that is done again after stopBuild', () async {
      final TestOwner<int> owner = TestOwner<int>();
      int builds = 0;
      final StreamTask<int> task = StreamTask<int>(
        build: () => Stream<int>.value(++builds),
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();

      task
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(2));
    });

    test('does not open a stream again after it is done', () async {
      final TestOwner<int> owner = TestOwner<int>();
      int builds = 0;
      final StreamTask<int> task = StreamTask<int>(
        build: () {
          builds++;
          return Stream<int>.value(1);
        },
        getState: owner.getState,
        setState: owner.setState,
      )..startBuild();
      addTearDown(task.dispose);
      await pumpEventQueue();

      task.startBuild();
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(1));
      expect(builds, 1);
    });
  });
}
