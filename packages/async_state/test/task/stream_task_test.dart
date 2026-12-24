import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Creates one [StreamController] per build call.
final class ControlledStreams<T> {
  ControlledStreams({this.onCancel});

  final FutureOr<void> Function()? onCancel;
  final List<StreamController<T>> controllers = [];

  int get count => controllers.length;

  StreamController<T> get last => controllers.last;

  Stream<T> call() {
    final StreamController<T> controller = StreamController<T>(
      onCancel: onCancel,
    );
    controllers.add(controller);
    return controller.stream;
  }
}

/// A stream whose [listen] always throws.
final class _ThrowingStream extends Stream<int> {
  const _ThrowingStream(this.error);

  final Object error;

  @override
  StreamSubscription<int> listen(
    void Function(int event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    throw error;
  }
}

/// Tests behavior specific to [StreamTask].
///
/// Behavior shared by every task is tested in `async_task_test.dart`.
void main() {
  late TestOwner<int> owner;
  late ControlledStreams<int> streams;
  late List<Object> reportedErrors;
  late List<AsyncTask<Object?>> createdTasks;
  late StreamTask<int> task;

  StreamTask<int> createTask({
    Stream<int> Function()? build,
    bool startBuild = true,
  }) {
    task = StreamTask<int>(
      build: build ?? streams.call,
      getState: owner.getState,
      setState: owner.setState,
      onError: (Object error, _) => reportedErrors.add(error),
    );
    if (startBuild) task.startBuild();
    createdTasks.add(task);
    return task;
  }

  /// Creates a task whose stream has emitted [value].
  Future<void> createLoadedTask(int value) async {
    createTask();
    await pumpEventQueue();
    streams.last.add(value);
    await pumpEventQueue();
    owner.published.clear();
  }

  setUp(() {
    owner = TestOwner<int>();
    streams = ControlledStreams<int>();
    reportedErrors = [];
    createdTasks = [];
  });

  tearDown(() {
    resetAsyncStateForTesting();
    for (final AsyncTask<Object?> created in createdTasks) {
      created.dispose();
    }
  });

  group('StreamTask', () {
    group('activation and events', () {
      test('subscribes automatically after construction', () async {
        createTask();

        expect(streams.count, 0);

        await pumpEventQueue();

        expect(streams.count, 1);
        expect(streams.last.hasListener, isTrue);
        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test('does not subscribe automatically when disabled', () async {
        createTask(startBuild: false);
        await pumpEventQueue();

        expect(streams.count, 0);

        await task.refresh();

        expect(streams.last.hasListener, isTrue);
      });

      test('publishes each event as AsyncData', () async {
        createTask();
        await pumpEventQueue();

        streams.last
          ..add(1)
          ..add(2);
        await pumpEventQueue();

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(1),
          const AsyncData<int>(2),
        ]);
      });

      test('publishes an empty collection event as AsyncData', () async {
        final TestOwner<List<int>> listOwner = TestOwner<List<int>>();
        final StreamController<List<int>> controller =
            StreamController<List<int>>();
        final StreamTask<List<int>> listTask = StreamTask<List<int>>(
          build: () => controller.stream,
          getState: listOwner.getState,
          setState: listOwner.setState,
        )..startBuild();
        addTearDown(listTask.dispose);
        await pumpEventQueue();

        controller.add([]);
        await pumpEventQueue();

        expect(listOwner.state.isData, isTrue);
        expect(listOwner.state.data, isEmpty);
      });

      test('handles a synchronous stream that emits during listen', () async {
        createTask(build: () => Stream<int>.value(7));
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(7));
      });
    });

    group('overridden build', () {
      test('is used instead of a callback', () async {
        final StreamController<int> controller = StreamController<int>();
        addTearDown(controller.close);
        final _MessagesTask subclass = _MessagesTask(
          source: controller.stream,
          getState: owner.getState,
          setState: owner.setState,
        )..startBuild();
        createdTasks.add(subclass);
        await pumpEventQueue();

        controller.add(3);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(3));
      });

      test('publishes AsyncError when no build is available', () async {
        final StreamTask<int> missing = StreamTask<int>(
          getState: owner.getState,
          setState: owner.setState,
          onError: (Object error, _) => reportedErrors.add(error),
        )..startBuild();
        createdTasks.add(missing);
        await pumpEventQueue();

        final AsyncError<int> state = owner.state as AsyncError<int>;
        expect(
          state.error,
          isA<UnimplementedError>().having(
            (UnimplementedError error) => error.message,
            'message',
            'StreamTask<int> has no build: pass `build` to the constructor '
                'or override the build method.',
          ),
        );
        expect(reportedErrors, [same(state.error)]);
      });
    });

    group('subscription', () {
      test('refresh completes once subscribed, before any event', () async {
        createTask(startBuild: false);

        await task.refresh();

        expect(streams.last.hasListener, isTrue);
        expect(owner.state, const AsyncLoading<int>());
      });

      test('later stream errors do not fail the refresh', () async {
        createTask(startBuild: false);

        await task.refresh();
        streams.last.addError(const TestError('stream'));
        await pumpEventQueue();

        expect(reportedErrors, [const TestError('stream')]);
      });

      test('stays subscribed after errors', () async {
        createTask();
        await pumpEventQueue();

        streams.last
          ..addError(const TestError('first'))
          ..addError(const TestError('second'));
        await pumpEventQueue();

        expect(streams.last.hasListener, isTrue);
        expect(reportedErrors, [
          const TestError('first'),
          const TestError('second'),
        ]);
      });

      test('a stream completed during listen is not retained', () async {
        final _EagerStream stream = _EagerStream([1], close: true);

        createTask(build: () => stream);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));

        task.invalidate();
        await pumpEventQueue();

        expect(stream.isCancelled, isFalse);
      });

      test(
        'cancels a stream that made its build outdated during listen',
        () async {
          final _EagerStream stream = _EagerStream([1]);
          owner.onPublish = (AsyncState<int> next) {
            if (next == const AsyncData<int>(1)) task.invalidate();
          };

          createTask(build: () => stream);
          await pumpEventQueue();

          expect(stream.isCancelled, isTrue);
          expect(owner.state, const AsyncData<int>(1));
        },
      );

      test('does not subscribe when build makes itself outdated', () async {
        createTask(
          build: () {
            task.invalidate();
            return streams();
          },
        );
        await pumpEventQueue();

        expect(streams.last.hasListener, isFalse);
      });
    });

    group('stream errors', () {
      test('an error before data becomes a mapped AsyncError', () async {
        const ErrorInfo info = ErrorInfo(message: 'mapped');
        const TestError error = TestError('stream');

        configureAsyncState(errorInfoMapper: (_, _) => info);
        createTask();
        await pumpEventQueue();
        streams.last.addError(error);
        await pumpEventQueue();

        final AsyncError<int> state = owner.state as AsyncError<int>;
        expect(state.error, error);
        expect(state.errorInfo, info);
        expect(state.onRetry, isNotNull);
        expect(reportedErrors, [error]);
      });

      test('an error after data keeps the data', () async {
        await createLoadedTask(1);

        streams.last.addError(const TestError('stream'));
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
        expect(reportedErrors, [const TestError('stream')]);
      });

      test('data after an error recovers', () async {
        createTask();
        await pumpEventQueue();
        streams.last.addError(const TestError('stream'));
        await pumpEventQueue();

        streams.last.add(1);
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
        expect(streams.last.hasListener, isTrue);
      });

      test('a synchronous throw from build becomes AsyncError', () async {
        createTask(build: () => throw const TestError('build'));
        await pumpEventQueue();

        expect(
          (owner.state as AsyncError<int>).error,
          const TestError('build'),
        );
      });

      test('a throwing listen becomes AsyncError', () async {
        createTask(build: () => const _ThrowingStream(TestError('listen')));
        await pumpEventQueue();

        expect(
          (owner.state as AsyncError<int>).error,
          const TestError('listen'),
        );
      });

      test('a refresh setup failure propagates and keeps data', () async {
        bool fail = false;
        createTask(
          build: () => fail ? throw const TestError('setup') : streams(),
        );
        await pumpEventQueue();
        streams.last.add(1);
        await pumpEventQueue();

        fail = true;

        await expectLater(task.refresh(), throwsA(const TestError('setup')));
        expect(owner.state, const AsyncData<int>(1));
      });
    });

    group('completion', () {
      test('keeps the last data when the stream completes', () async {
        await createLoadedTask(1);

        await streams.last.close();
        await pumpEventQueue();

        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
      });

      test('keeps the state when the stream completes without data', () async {
        createTask(build: () => const Stream<int>.empty());
        await pumpEventQueue();

        expect(owner.published, [const AsyncLoading<int>()]);
      });

      test('keeps an AsyncError when the stream completes', () async {
        createTask();
        await pumpEventQueue();
        streams.last.addError(const TestError('stream'));
        await streams.last.close();
        await pumpEventQueue();

        expect(owner.state, isA<AsyncError<int>>());
      });
    });

    group('refresh', () {
      test('resubscribes, keeps data and ignores the old stream', () async {
        await createLoadedTask(1);
        final StreamController<int> previous = streams.last;

        await task.refresh();

        expect(streams.count, 2);
        expect(previous.hasListener, isFalse);
        expect(owner.published, isEmpty);

        streams.last.add(2);
        await pumpEventQueue();

        expect(owner.published, [const AsyncData<int>(2)]);
      });

      test(
        'waits for the previous cancellation before resubscribing',
        () async {
          final Completer<void> cancellation = Completer<void>();
          streams = ControlledStreams<int>(onCancel: () => cancellation.future);
          await createLoadedTask(1);

          final Future<void> refresh = task.refresh();
          await pumpEventQueue();

          expect(streams.count, 1);

          cancellation.complete();
          await refresh;

          expect(streams.count, 2);
        },
      );

      test('reports a failing cancellation and still resubscribes', () async {
        final List<Object> zoneErrors = <Object>[];

        await runZonedGuarded(() async {
          streams = ControlledStreams<int>(
            onCancel: () => throw const TestError('cancel'),
          );
          await createLoadedTask(1);

          await task.refresh();
          expect(streams.count, 2);

          // Cancels the replacement too, which also fails.
          task.dispose();
          await pumpEventQueue();
        }, (Object e, _) => zoneErrors.add(e));

        expect(zoneErrors, [
          const TestError('cancel'),
          const TestError('cancel'),
        ]);
      });
    });

    group('rebuild', () {
      test('clears data and subscribes with the latest inputs', () async {
        String roomId = 'a';
        final List<String> rooms = <String>[];

        createTask(
          build: () {
            rooms.add(roomId);
            return streams();
          },
        );
        await pumpEventQueue();
        streams.last.add(1);
        await pumpEventQueue();
        owner.published.clear();

        roomId = 'b';
        await task.rebuild();
        streams.last.add(2);
        await pumpEventQueue();

        expect(rooms, ['a', 'b']);
        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(2),
        ]);
      });

      test('events from a replaced subscription are ignored', () async {
        await createLoadedTask(1);
        final StreamController<int> previous = streams.last;

        final Future<void> rebuild = task.rebuild();
        // The old subscription is still attached until the rebuild starts.
        previous.add(99);
        await rebuild;
        await pumpEventQueue();

        expect(owner.state, const AsyncLoading<int>());
      });
    });

    group('invalidate', () {
      test('cancels the subscription and keeps the state', () async {
        await createLoadedTask(1);

        task.invalidate();
        await pumpEventQueue();

        expect(streams.last.hasListener, isFalse);
        expect(owner.state, const AsyncData<int>(1));
        expect(owner.published, isEmpty);
        expect(streams.count, 1);
      });

      test('ignores events of a subscription still being set up', () async {
        final Completer<void> cancellation = Completer<void>();
        streams = ControlledStreams<int>(onCancel: () => cancellation.future);
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        task.invalidate();
        cancellation.complete();
        await refresh;
        await pumpEventQueue();

        expect(streams.count, 1);
        expect(owner.published, isEmpty);
      });

      test('a later refresh subscribes again', () async {
        await createLoadedTask(1);
        task.invalidate();

        await task.refresh();
        streams.last.add(2);
        await pumpEventQueue();

        expect(streams.count, 2);
        expect(owner.state, const AsyncData<int>(2));
      });
    });

    group('publish', () {
      test('an async* build publishing after an await is protected', () async {
        final Completer<void> gate = Completer<void>();

        Stream<int> watch() async* {
          await gate.future;
          task.publish(const AsyncData<int>(99));
          yield 1;
        }

        int call = 0;
        createTask(build: () => ++call == 1 ? watch() : streams());
        await pumpEventQueue();

        // Cancelling a suspended async* stream completes once it resumes, so
        // the rebuild waits for the gate.
        final Future<void> rebuild = task.rebuild();
        await pumpEventQueue();
        gate.complete();
        await rebuild;
        await pumpEventQueue();

        expect(owner.published, isNot(contains(const AsyncData<int>(99))));
        expect(owner.state, const AsyncLoading<int>());
      });

      test('a current async* build can publish', () async {
        Stream<int> watch() async* {
          task.publish(const AsyncData<int>(0));
          yield 1;
        }

        createTask(build: watch);
        await pumpEventQueue();

        expect(owner.published, [
          const AsyncLoading<int>(),
          const AsyncData<int>(0),
          const AsyncData<int>(1),
        ]);
      });
    });

    group('whenOutdated', () {
      test('is available in build and completes on rebuild', () async {
        final List<Future<void>> signals = <Future<void>>[];
        createTask(
          build: () {
            signals.add(task.whenOutdated);
            return streams();
          },
        );
        await pumpEventQueue();

        bool completed = false;
        signals.first.then((void _) => completed = true);
        await pumpEventQueue();
        expect(completed, isFalse);

        await task.rebuild();
        await pumpEventQueue();

        expect(completed, isTrue);
      });

      test('is available in an async* build after an await', () async {
        final Completer<void> gate = Completer<void>();
        final List<Future<void>> signals = <Future<void>>[];

        Stream<int> watch() async* {
          await gate.future;
          signals.add(task.whenOutdated);
          yield 1;
        }

        createTask(build: watch);
        await pumpEventQueue();
        gate.complete();
        await pumpEventQueue();

        expect(signals, hasLength(1));
        expect(owner.state, const AsyncData<int>(1));
      });
    });

    group('disposal', () {
      test('cancels the active subscription', () async {
        await createLoadedTask(1);

        task.dispose();
        await pumpEventQueue();

        expect(streams.last.hasListener, isFalse);
        expect(task.isDisposed, isTrue);
      });

      test('ignores events emitted after disposal', () async {
        createTask();
        await pumpEventQueue();
        owner.published.clear();
        final StreamController<int> controller = streams.last;

        task.dispose();
        controller
          ..add(1)
          ..addError(const TestError('late'));
        await pumpEventQueue();

        expect(owner.published, isEmpty);
        expect(reportedErrors, isEmpty);
      });

      test('a stream created during disposal is never subscribed', () async {
        final Completer<void> cancellation = Completer<void>();
        streams = ControlledStreams<int>(onCancel: () => cancellation.future);
        await createLoadedTask(1);

        final Future<void> refresh = task.refresh();
        await pumpEventQueue();
        task.dispose();
        cancellation.complete();
        await refresh;

        expect(streams.count, 1);
      });
    });
  });
}

/// A stream that delivers [values] synchronously, before `listen` returns.
final class _EagerStream extends Stream<int> {
  _EagerStream(this.values, {this.close = false});

  final List<int> values;

  /// Whether the stream completes during `listen`.
  final bool close;

  final StreamController<int> _controller = StreamController<int>();

  /// Whether the returned subscription has been cancelled.
  bool isCancelled = false;

  @override
  StreamSubscription<int> listen(
    void Function(int event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    values.forEach(onData!);
    if (close) onDone!();

    _controller.onCancel = () => isCancelled = true;
    return _controller.stream.listen(null);
  }
}

/// A reusable task that watches one source.
final class _MessagesTask extends StreamTask<int> {
  _MessagesTask({
    required this.source,
    required super.getState,
    required super.setState,
  });

  final Stream<int> source;

  @override
  Stream<int> build() => source;
}
