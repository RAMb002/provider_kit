import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_cubits.dart';
import '../helpers/uncaught_errors.dart';

class _OrderedCubit extends FutureCubit<int> {
  _OrderedCubit(
    this.log, {
    this.failToInitialize = false,
    super.startInitialBuild,
  }) {
    log.add('constructor body');
  }

  final List<String> log;
  final bool failToInitialize;

  @override
  void onInitialize() {
    super.onInitialize();
    log.add('onInitialize');
    if (failToInitialize) throw StateError('initialize failed');
  }

  @override
  Future<int> build() async {
    log.add('build');
    return 1;
  }
}

/// Refreshes a failed Cubit when the connection comes back.
mixin _RefreshWhenOnline<T> on AsyncCubit<T> {
  Stream<bool> get onlineChanges;

  @override
  void onInitialize() {
    super.onInitialize();
    onlineChanges
        .listen((isOnline) {
          if (isOnline && state.isError) refresh();
        })
        .disposeWith(this);
  }
}

class _OnlineFutureCubit extends TestFutureCubit<int>
    with _RefreshWhenOnline<int> {
  _OnlineFutureCubit(super.load, this.onlineChanges);

  @override
  final Stream<bool> onlineChanges;
}

class _OnlineStreamCubit extends TestStreamCubit<int>
    with _RefreshWhenOnline<int> {
  _OnlineStreamCubit(super.open, this.onlineChanges);

  @override
  final Stream<bool> onlineChanges;
}

void main() {
  group('initial build', () {
    test('starts loading and builds in a microtask', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () async => 1,
        loadingMessage: 'Loading',
      );
      addTearDown(cubit.close);

      expect(cubit.state, const AsyncLoading<int>('Loading'));
      expect(cubit.builds, 0);

      await pumpEventQueue();

      expect(cubit.builds, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });

    test('waits for refresh when startInitialBuild is false', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.state, const AsyncInitial<int>());
      expect(cubit.builds, 0);

      await cubit.refresh();

      expect(cubit.state, const AsyncData<int>(1));
    });

    test('keeps a custom loading state while it runs', () async {
      final Completer<int> result = Completer();
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () => result.future,
        initialState: const AsyncLoading('Restoring', 0.5),
      );
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.builds, 1);
      expect(cubit.state, const AsyncLoading<int>('Restoring', 0.5));

      result.complete(1);
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(1));
    });

    test('keeps initial data while it runs', () async {
      final Completer<int> result = Completer();
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () => result.future,
        initialState: const AsyncData(0),
      );
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(0));

      result.complete(1);
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(1));
    });
  });

  group('onInitialize', () {
    test('runs once, between construction and the initial build', () async {
      final List<String> log = [];
      final _OrderedCubit cubit = _OrderedCubit(log);
      addTearDown(cubit.close);

      expect(log, ['constructor body']);

      await pumpEventQueue();

      expect(log, ['constructor body', 'onInitialize', 'build']);
    });

    test(
      'runs before the build of a refresh right after construction',
      () async {
        final List<String> log = [];
        final _OrderedCubit cubit = _OrderedCubit(
          log,
          startInitialBuild: false,
        );
        addTearDown(cubit.close);

        await cubit.refresh();
        await pumpEventQueue();

        expect(log, ['constructor body', 'onInitialize', 'build']);
      },
    );

    test('runs without an initial build', () async {
      final List<String> log = [];
      final _OrderedCubit cubit = _OrderedCubit(log, startInitialBuild: false);
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(log, ['constructor body', 'onInitialize']);
      expect(cubit.state, const AsyncInitial<int>());
    });

    test('does not run once the Cubit is closed', () async {
      final List<String> log = [];

      await _OrderedCubit(log).close();
      await pumpEventQueue();

      expect(log, ['constructor body']);
    });

    test('a failure does not stop the initial build', () async {
      final List<String> log = [];
      late final _OrderedCubit cubit;

      final List<Object> uncaught = await runCatchingUncaught(() async {
        cubit = _OrderedCubit(log, failToInitialize: true);
        await pumpEventQueue();
      });
      addTearDown(cubit.close);

      expect(uncaught.single, isStateError);
      expect(log, ['constructor body', 'onInitialize', 'build']);
      expect(cubit.state, const AsyncData<int>(1));
    });
  });

  group('close', () {
    test('drops the result of a running build', () async {
      final Completer<int> result = Completer();
      final TestFutureCubit<int> cubit = TestFutureCubit(() => result.future);
      await pumpEventQueue();

      final List<Object> uncaught = await runCatchingUncaught(() async {
        await cubit.close();
        result.complete(1);
        await pumpEventQueue();
      });

      expect(cubit.state, const AsyncLoading<int>());
      expect(uncaught, isEmpty);
    });

    test('drops the failure of a running build', () async {
      final Completer<int> result = Completer();
      final TestFutureCubit<int> cubit = TestFutureCubit(() => result.future);
      await pumpEventQueue();

      final List<Object> uncaught = await runCatchingUncaught(() async {
        await cubit.close();
        result.completeError(StateError('late'));
        await pumpEventQueue();
      });

      expect(cubit.state, const AsyncLoading<int>());
      expect(cubit.errors, isEmpty);
      expect(uncaught, isEmpty);
    });

    test('releases whoever waits for a refresh', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () => Completer<int>().future,
      );
      await pumpEventQueue();
      final Future<void> refresh = cubit.refresh();

      await cubit.close();

      await expectLater(refresh, completes);
    });

    test('makes every call that starts or stops a build do '
        'nothing', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
      await pumpEventQueue();

      await cubit.close();
      await cubit.refresh();
      await cubit.rebuild();
      await cubit.invalidate();
      cubit
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(cubit.builds, 1);
    });
  });

  group('AsyncCubit', () {
    test('is AsyncOperations and a source', () {
      final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
      addTearDown(cubit.close);

      expect(cubit, isA<AsyncOperations>());
      expect(cubit, isA<StateSource<AsyncState<int>>>());
    });

    test('a mixin on it works with FutureCubit', () async {
      final StreamController<bool> online = StreamController.broadcast();
      addTearDown(online.close);
      bool isOffline = true;
      final _OnlineFutureCubit cubit = _OnlineFutureCubit(() async {
        if (isOffline) throw StateError('offline');
        return 1;
      }, online.stream);
      await pumpEventQueue();
      expect(cubit.state.isError, isTrue);

      isOffline = false;
      online.add(true);
      await pumpEventQueue();
      expect(cubit.state, const AsyncData<int>(1));

      await cubit.close();
      expect(online.hasListener, isFalse);
    });

    test('a mixin on it works with StreamCubit', () async {
      final StreamController<bool> online = StreamController.broadcast();
      addTearDown(online.close);
      bool isOffline = true;
      final _OnlineStreamCubit cubit = _OnlineStreamCubit(() {
        if (isOffline) return Stream.error(StateError('offline'));
        return Stream.value(1);
      }, online.stream);
      await pumpEventQueue();
      expect(cubit.state.isError, isTrue);

      isOffline = false;
      online.add(true);
      await pumpEventQueue();
      expect(cubit.state, const AsyncData<int>(1));

      await cubit.close();
      expect(online.hasListener, isFalse);
    });
  });
}
