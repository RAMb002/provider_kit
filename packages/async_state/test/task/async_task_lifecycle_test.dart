import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_owner.dart';

/// Records the lifecycle calls of the task it's mixed into.
mixin _RecordsLifecycle<T> on AsyncTask<T> {
  final List<String> calls = [];

  @override
  void onInitialize() {
    super.onInitialize();
    calls.add('initialize: ${state.runtimeType}');
  }

  @override
  void dispose() {
    calls.add('dispose');
    super.dispose();
  }
}

class _RecordingFutureTask<T> = FutureTask<T> with _RecordsLifecycle<T>;

class _RecordingStreamTask<T> = StreamTask<T> with _RecordsLifecycle<T>;

final class _ThrowingTask extends FutureTask<int> {
  _ThrowingTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  void onInitialize() {
    super.onInitialize();
    throw StateError('setup failed');
  }
}

final class _DisposingTask extends FutureTask<int> {
  _DisposingTask({
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  void onInitialize() {
    super.onInitialize();
    dispose();
  }
}

void main() {
  late TestOwner<int> owner;

  setUp(() => owner = TestOwner<int>(const AsyncLoading<int>()));

  group('AsyncTask lifecycle', () {
    test('state reads the owner through getState', () {
      final FutureTask<int> task = FutureTask<int>(
        build: () async => 1,
        getState: owner.getState,
        setState: owner.setState,
        startInitialBuild: false,
      );

      expect(task.state, const AsyncLoading<int>());

      owner.state = const AsyncData<int>(2);

      expect(task.state, const AsyncData<int>(2));
      task.dispose();
    });

    test(
      'onInitialize runs once in a microtask, before the first build',
      () async {
        final List<String> builds = [];
        final _RecordingFutureTask<int> task = _RecordingFutureTask<int>(
          build: () async {
            builds.add('build');
            return 1;
          },
          getState: owner.getState,
          setState: owner.setState,
        );

        expect(task.calls, isEmpty);

        await Future<void>.delayed(Duration.zero);

        expect(task.calls, ['initialize: AsyncLoading<int>']);
        expect(builds, ['build']);
        expect(owner.state, const AsyncData<int>(1));

        await task.refresh();

        expect(task.calls, ['initialize: AsyncLoading<int>']);
        task.dispose();
      },
    );

    test('onInitialize runs without an initial build', () async {
      int buildCount = 0;
      final _RecordingFutureTask<int> task = _RecordingFutureTask<int>(
        build: () async => ++buildCount,
        getState: owner.getState,
        setState: owner.setState,
        startInitialBuild: false,
      );

      await Future<void>.delayed(Duration.zero);

      expect(task.calls, ['initialize: AsyncLoading<int>']);
      expect(buildCount, 0);
      task.dispose();
    });

    test('a task disposed before its microtask skips onInitialize', () async {
      int buildCount = 0;
      final _RecordingFutureTask<int> task = _RecordingFutureTask<int>(
        build: () async => ++buildCount,
        getState: owner.getState,
        setState: owner.setState,
      )..dispose();

      await Future<void>.delayed(Duration.zero);

      expect(task.calls, ['dispose']);
      expect(buildCount, 0);
    });

    test(
      'an error in onInitialize is uncaught, and the build still starts',
      () async {
        final List<Object> uncaught = [];
        late _ThrowingTask task;

        await runZonedGuarded(() async {
          task = _ThrowingTask(
            build: () async => 1,
            getState: owner.getState,
            setState: owner.setState,
          );
          await Future<void>.delayed(Duration.zero);
        }, (error, stackTrace) => uncaught.add(error));

        expect(uncaught, [isA<StateError>()]);
        expect(owner.state, const AsyncData<int>(1));
        task.dispose();
      },
    );

    test('a task disposed in onInitialize starts no build', () async {
      int buildCount = 0;
      final _DisposingTask task = _DisposingTask(
        build: () async => ++buildCount,
        getState: owner.getState,
        setState: owner.setState,
      );

      await Future<void>.delayed(Duration.zero);

      expect(task.isDisposed, isTrue);
      expect(buildCount, 0);
    });

    test('a mixin on AsyncTask also works on StreamTask', () async {
      final StreamController<int> controller = StreamController<int>();
      final _RecordingStreamTask<int> task = _RecordingStreamTask<int>(
        build: () => controller.stream,
        getState: owner.getState,
        setState: owner.setState,
      );

      await Future<void>.delayed(Duration.zero);
      controller.add(3);
      await Future<void>.delayed(Duration.zero);

      expect(task.calls, ['initialize: AsyncLoading<int>']);
      expect(task.state, const AsyncData<int>(3));

      task.dispose();
      await controller.close();

      expect(task.calls, ['initialize: AsyncLoading<int>', 'dispose']);
    });
  });
}
