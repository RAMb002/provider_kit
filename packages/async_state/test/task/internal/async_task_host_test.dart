// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:async_state/src/task/async_task.dart'
    show abandonAsyncTaskBuild, attachAsyncTaskHost;
import 'package:async_state/src/task/internal/async_task_host.dart';
import 'package:test/test.dart';

import '../../support/controlled_builds.dart';
import '../../support/test_error.dart';
import '../../support/test_owner.dart';

/// Records what a task announces, and starts requested work only when
/// [startsWork] is `true`.
final class _Host implements AsyncTaskHost {
  _Host({this.startsWork = true});

  bool startsWork;

  /// What a caller receives while [startsWork] is `false`.
  Future<void> answer = Future<void>.value();

  /// Whether each requested operation was a rebuild, in order.
  final List<bool> requests = <bool>[];

  /// The operations that were not started.
  final List<Future<void> Function()> held = <Future<void> Function()>[];

  /// Whether each opened stream has ended, in order.
  final List<bool> ended = <bool>[];

  /// How often `ensureLoaded` joined a running load.
  int joined = 0;

  /// The errors of `ensureLoaded` calls that found no data.
  final List<Object> missing = <Object>[];

  @override
  bool hasPendingLoad = false;

  @override
  bool hasPendingRebuild = false;

  /// The error that rejects `startBuild`, if any.
  Object? startError;

  /// How often `startBuild` was called.
  int starts = 0;

  @override
  void onStartBuild() {
    starts++;
    if (startError case final Object error) throw error;
  }

  @override
  Future<void> runOperation(
    Future<void> Function() operation, {
    required bool isRebuild,
  }) {
    requests.add(isRebuild);
    if (startsWork) return operation();

    held.add(operation);
    return answer;
  }

  @override
  void onLoadJoined() => joined++;

  @override
  void onDataMissing(StateError error) => missing.add(error);

  @override
  void onStreamStarted(Future<void> ended) {
    final int index = this.ended.length;
    this.ended.add(false);
    ended.whenComplete(() => this.ended[index] = true);
  }
}

/// A task whose [refresh] does something of its own first.
final class _LoggingTask extends FutureTask<int> {
  _LoggingTask({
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
  late TestOwner<int> owner;
  late ControlledBuilds<int> builds;

  setUp(() {
    owner = TestOwner<int>();
    builds = ControlledBuilds<int>();
  });

  FutureTask<int> createTask(_Host host) {
    final FutureTask<int> task = FutureTask<int>(
      build: builds.call,
      getState: owner.getState,
      setState: owner.setState,
    );
    addTearDown(task.dispose);
    attachAsyncTaskHost(task, host);
    return task;
  }

  group('A task with a host', () {
    test('announces every refresh and rebuild, then works as usual', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);

      final Future<void> refresh = task.refresh();
      expect(host.requests, [false]);
      expect(owner.state, const AsyncLoading<int>());
      builds.last.complete(1);
      await refresh;
      expect(owner.state, const AsyncData<int>(1));

      final Future<void> rebuild = task.rebuild();
      expect(host.requests, [false, true]);
      await pumpEventQueue();
      expect(owner.state, const AsyncLoading<int>());
      builds.last.complete(2);
      await rebuild;
      expect(owner.state, const AsyncData<int>(2));
      expect(builds.count, 2);
    });

    test('passes the failure of a started operation to the caller', () async {
      final FutureTask<int> task = createTask(_Host());

      final Future<void> refresh = task.refresh();
      builds.last.completeError(const TestError('failed'));

      await expectLater(refresh, throwsA(const TestError('failed')));
      expect(owner.state.isError, isTrue);
    });

    test('does nothing while the host holds the work back', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);

      await task.refresh();
      await task.rebuild();
      await pumpEventQueue();

      expect(host.requests, [false, true]);
      expect(builds.count, 0);
      expect(owner.published, isEmpty);
    });

    test('replaces the running load once the host starts an '
        'invalidate', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      task.refresh().ignore();

      host.startsWork = false;
      task.invalidate().ignore();
      await pumpEventQueue();
      expect(host.requests, [false, false]);
      expect(builds.count, 1);

      host.startsWork = true;
      final Future<void> refresh = task.refresh();
      await pumpEventQueue();
      expect(builds.count, 2);
      builds.calls.first.complete(1);
      builds.last.complete(2);
      await refresh;

      expect(owner.published, [
        const AsyncLoading<int>(),
        const AsyncData<int>(2),
      ]);
    });

    test('passes an invalidate on while a requested load has not '
        'started', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);
      await task.refresh();

      await task.invalidate();
      expect(host.requests, [false]);

      host.hasPendingLoad = true;
      await task.invalidate();
      expect(host.requests, [false, false]);
    });

    test('still counts as started when its build is abandoned', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      final Future<void> refresh = task.refresh();

      abandonAsyncTaskBuild(task);
      await refresh;
      builds.last.complete(1);
      task.startBuild();
      await pumpEventQueue();
      expect(builds.count, 1);
      expect(owner.published, [const AsyncLoading<int>()]);

      task.invalidate().ignore();
      await pumpEventQueue();
      expect(builds.count, 2);
    });

    test('loads when the host starts held work later', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);
      await task.refresh();

      final Future<void> work = host.held.single();
      expect(owner.state, const AsyncLoading<int>());
      builds.last.complete(1);
      await work;

      expect(owner.state, const AsyncData<int>(1));
    });

    test('gives the caller the answer of the host', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);

      host.answer = Future<void>.error(const TestError('answer'));
      await expectLater(task.refresh(), throwsA(const TestError('answer')));

      host.answer = Future<void>.error(const TestError('answer'));
      await expectLater(task.rebuild(), throwsA(const TestError('answer')));
    });

    test('never leaves a failed answer uncaught', () async {
      final List<Object> uncaught = <Object>[];

      await runZonedGuarded(() async {
        final _Host host = _Host(startsWork: false);
        final FutureTask<int> task = createTask(host);

        host.answer = Future<void>.error(const TestError('refresh'));
        unawaited(task.refresh());
        host.answer = Future<void>.error(const TestError('rebuild'));
        unawaited(task.rebuild());
        await pumpEventQueue();
      }, (error, _) => uncaught.add(error));

      expect(uncaught, isEmpty);
    });

    test('announces a retry from an error state', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      final Future<void> refresh = task.refresh();
      builds.last.completeError(const TestError('failed'));
      await expectLater(refresh, throwsA(const TestError('failed')));
      host.requests.clear();

      (owner.state as AsyncError<int>).onRetry!();

      expect(host.requests, [false]);
    });

    test('announces an overridden refresh once', () async {
      final _Host host = _Host();
      final _LoggingTask task = _LoggingTask(
        build: builds.call,
        getState: owner.getState,
        setState: owner.setState,
      );
      addTearDown(task.dispose);
      attachAsyncTaskHost(task, host);

      unawaited(task.refresh());

      expect(task.refreshes, 1);
      expect(host.requests, [false]);
    });

    test('announces nothing once disposed', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host)..dispose();

      task.startBuild();
      await task.refresh();
      await task.rebuild();

      expect(host.starts, 0);
      expect(host.requests, isEmpty);
      expect(builds.count, 0);
    });
  });

  group('startBuild with a host', () {
    test('asks the host once for the first build', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host)..startBuild();

      expect(host.starts, 1);
      expect(host.requests, isEmpty);

      await pumpEventQueue();
      expect(host.requests, [false]);

      builds.last.complete(1);
      await pumpEventQueue();
      task.startBuild();
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(1));
      expect(host.requests, [false]);
      expect(builds.count, 1);
    });

    test('starts the build when the host lets it work later', () async {
      owner = TestOwner<int>(const AsyncLoading<int>('Starting'));
      final _Host host = _Host(startsWork: false);
      createTask(host).startBuild();
      await pumpEventQueue();

      expect(builds.count, 0);

      final Future<void> build = host.held.single();
      builds.last.complete(1);
      await build;

      expect(owner.published, <AsyncState<int>>[const AsyncData<int>(1)]);
    });

    test('asks for nothing while a requested load has not started', () async {
      final _Host host = _Host(startsWork: false)..hasPendingLoad = true;
      createTask(host).startBuild();
      await pumpEventQueue();

      expect(host.requests, isEmpty);
    });

    test('asks for nothing while a rebuild is about to start', () async {
      final _Host host = _Host();
      createTask(host)
        ..startBuild()
        ..rebuild().ignore();
      await pumpEventQueue();

      expect(host.requests, [true]);
      expect(builds.count, 1);
    });

    test('starts nothing when the host rejects it', () async {
      final _Host host = _Host()..startError = StateError('not here');
      final FutureTask<int> task = createTask(host);

      expect(task.startBuild, throwsStateError);
      await pumpEventQueue();

      expect(host.requests, isEmpty);
      expect(builds.count, 0);
    });
  });

  group('ensureLoaded with a host', () {
    test('asks the host for the load, and returns its data', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);

      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();
      expect(host.requests, [false]);
      builds.last.complete(1);

      expect(await data, 1);
    });

    test('returns the data that a held load published', () async {
      final _Host host = _Host(startsWork: false);
      final Completer<void> loaded = Completer<void>();
      host.answer = loaded.future;
      final FutureTask<int> task = createTask(host);

      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();
      host.held.single().whenComplete(loaded.complete).ignore();
      builds.last.complete(1);

      expect(await data, 1);
      expect(host.requests, [false]);
    });

    test('fails with the error of a held load that failed', () async {
      final _Host host = _Host(startsWork: false);
      final Completer<void> loaded = Completer<void>();
      host.answer = loaded.future;
      final FutureTask<int> task = createTask(host);

      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();
      // The host answers its callers normally, even after a failure.
      host.held.single().whenComplete(loaded.complete).ignore();
      builds.last.completeError(const TestError('failed'));

      await expectLater(data, throwsA(const TestError('failed')));
    });

    test('waits for a rebuild that the host has not started yet', () async {
      owner.state = const AsyncData<int>(1);
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);
      final Completer<void> loaded = Completer<void>();
      host.answer = loaded.future;

      unawaited(task.rebuild());
      host.hasPendingRebuild = true;
      int? data;
      unawaited(task.ensureLoaded().then((value) => data = value));
      await pumpEventQueue();
      expect(data, isNull);

      host.hasPendingRebuild = false;
      host.held.first().whenComplete(loaded.complete).ignore();
      await pumpEventQueue();
      expect(data, isNull);

      builds.last.complete(2);
      await pumpEventQueue();
      expect(data, 2);
    });

    group('while a requested load has not started', () {
      late _Host host;
      late FutureTask<int> task;
      late Future<void> running;
      late Completer<void> requested;

      /// Requests a load that the host holds back while another one runs.
      Future<void> requestDuringLoad({required bool isRebuild}) async {
        host = _Host();
        task = createTask(host);
        running = task.refresh();

        requested = Completer<void>();
        host
          ..startsWork = false
          ..answer = requested.future
          ..hasPendingLoad = true
          ..hasPendingRebuild = isRebuild;
        unawaited(isRebuild ? task.rebuild() : task.refresh());
      }

      /// Starts the requested load.
      void startRequested() {
        host
          ..startsWork = true
          ..hasPendingLoad = false
          ..hasPendingRebuild = false;
        host.held.first().whenComplete(requested.complete).ignore();
      }

      test('waits for the rebuild after the running load', () async {
        await requestDuringLoad(isRebuild: true);
        int? data;
        unawaited(task.ensureLoaded().then((value) => data = value));

        builds.last.complete(1);
        await pumpEventQueue();
        expect(owner.state, const AsyncData<int>(1));
        expect(data, isNull);

        startRequested();
        await pumpEventQueue();
        builds.last.complete(2);
        await pumpEventQueue();
        expect(data, 2);
        expect(builds.count, 2);
      });

      test('waits for the rebuild when the running load fails', () async {
        await requestDuringLoad(isRebuild: true);
        final Future<int> data = task.ensureLoaded();

        final Future<void> failure = expectLater(
          running,
          throwsA(const TestError('replaced')),
        );
        builds.last.completeError(const TestError('replaced'));
        await failure;
        await pumpEventQueue();

        startRequested();
        await pumpEventQueue();
        builds.last.complete(2);
        expect(await data, 2);
      });

      test('waits for the load when the running one is stopped', () async {
        await requestDuringLoad(isRebuild: false);
        final Future<int> data = task.ensureLoaded();
        await pumpEventQueue();

        task.stopBuild();
        await pumpEventQueue();

        startRequested();
        await pumpEventQueue();
        builds.last.complete(2);
        expect(await data, 2);
      });

      test('fails when the host gives the load up', () async {
        await requestDuringLoad(isRebuild: true);
        final Future<int> data = task.ensureLoaded();
        await pumpEventQueue();

        task.stopBuild();
        await pumpEventQueue();
        host
          ..hasPendingLoad = false
          ..hasPendingRebuild = false;
        requested.complete();

        await expectLater(data, throwsStateError);
        expect(builds.count, 1);
      });
    });

    test('announces a running load that it joins', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      unawaited(task.refresh());

      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();
      expect(host.requests, [false]);
      expect(host.joined, 1);

      builds.last.complete(1);
      expect(await data, 1);
      expect(host.joined, 1);
    });

    test('does not announce a load that it requested itself', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);

      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();
      builds.last.complete(1);
      await data;

      expect(host.joined, 0);
    });

    test('announces the error before it fails without data', () async {
      final _Host host = _Host(startsWork: false);
      final FutureTask<int> task = createTask(host);

      await expectLater(
        task.ensureLoaded(),
        throwsA(
          isStateError.having(
            (error) => identical(error, host.missing.single),
            'is the announced error',
            isTrue,
          ),
        ),
      );
    });

    test('announces the error of a disposed task', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();

      task.dispose();

      await expectLater(data, throwsStateError);
      expect(host.missing, hasLength(1));
    });

    test('announces nothing when the load failed', () async {
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);
      final Future<int> data = task.ensureLoaded();
      await pumpEventQueue();

      builds.last.completeError(const TestError('failed'));

      await expectLater(data, throwsA(const TestError('failed')));
      expect(host.missing, isEmpty);
    });

    test('returns loaded data without asking the host', () async {
      owner.state = const AsyncData<int>(1);
      final _Host host = _Host();
      final FutureTask<int> task = createTask(host);

      expect(await task.ensureLoaded(), 1);
      expect(host.requests, isEmpty);
    });
  });

  group('A StreamTask with a host', () {
    late List<StreamController<int>> streams;

    setUp(() => streams = <StreamController<int>>[]);

    StreamTask<int> createStreamTask(
      _Host host, {
      Stream<int> Function()? build,
    }) {
      final StreamTask<int> task = StreamTask<int>(
        build:
            build ??
            () {
              streams.add(StreamController<int>());
              return streams.last.stream;
            },
        getState: owner.getState,
        setState: owner.setState,
      );
      addTearDown(task.dispose);
      attachAsyncTaskHost(task, host);
      return task;
    }

    test('stays started through data and errors, until it is done', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(host);
      await task.refresh();
      expect(host.ended, [false]);

      streams.last
        ..add(1)
        ..addError(const TestError('event'))
        ..add(2);
      await pumpEventQueue();
      expect(owner.state, const AsyncData<int>(2));
      expect(host.ended, [false]);

      await streams.last.close();
      await pumpEventQueue();
      expect(host.ended, [true]);
    });

    final Map<String, void Function(StreamTask<int> task)> replacements = {
      'refresh': (task) => task.refresh().ignore(),
      'invalidate': (task) => task.invalidate().ignore(),
      'rebuild': (task) => task.rebuild().ignore(),
    };

    for (final MapEntry(key: String name, value: replace)
        in replacements.entries) {
      test('ends and starts again on $name', () async {
        final _Host host = _Host();
        final StreamTask<int> task = createStreamTask(host);
        await task.refresh();

        replace(task);
        await pumpEventQueue();

        expect(host.ended, [true, false]);
      });
    }

    test('ends on stopBuild', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(host);
      await task.refresh();

      task.stopBuild();
      await pumpEventQueue();

      expect(host.ended, [true]);
    });

    test('ends when the build is abandoned', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(host);
      await task.refresh();

      abandonAsyncTaskBuild(task);
      await pumpEventQueue();

      expect(host.ended, [true]);
      expect(streams.single.hasListener, isFalse);
    });

    test('ends on dispose', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(host);
      await task.refresh();

      task.dispose();
      await pumpEventQueue();

      expect(host.ended, [true]);
    });

    test('announces the stream that startBuild opens', () async {
      final _Host host = _Host();
      createStreamTask(host).startBuild();
      await pumpEventQueue();

      expect(host.requests, [false]);
      expect(host.ended, [false]);
    });

    test('does not announce a stream that ends while it is opened', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(
        host,
        build: () => _SyncStream<int>(1),
      );

      await task.refresh();
      await pumpEventQueue();

      expect(owner.state, const AsyncData<int>(1));
      expect(host.ended, isEmpty);
    });

    test('does not announce a stream outdated while it is opened', () async {
      final _Host host = _Host();
      late final StreamTask<int> task;
      task = createStreamTask(
        host,
        build: () {
          final StreamController<int> stream = StreamController<int>(
            onListen: () => task.stopBuild(),
          );
          streams.add(stream);
          return stream.stream;
        },
      );

      await task.refresh();
      await pumpEventQueue();

      expect(streams.single.hasListener, isFalse);
      expect(host.ended, isEmpty);
    });

    test('does not announce a stream that failed to open', () async {
      final _Host host = _Host();
      final StreamTask<int> task = createStreamTask(
        host,
        build: () => throw const TestError('build'),
      );

      await expectLater(task.refresh(), throwsA(const TestError('build')));

      expect(host.ended, isEmpty);
    });
  });
}

/// A stream that delivers its only event and ends during `listen`.
final class _SyncStream<T> extends Stream<T> {
  _SyncStream(this._event);

  final T _event;

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    onData?.call(_event);
    onDone?.call();

    return const Stream<Never>.empty().listen(null);
  }
}
