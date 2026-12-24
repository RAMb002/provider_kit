// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_async_notifiers.dart';

class _OrderedNotifier extends FutureNotifier<int> {
  _OrderedNotifier(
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

/// Refreshes a failed notifier when the connection comes back.
mixin _RefreshWhenOnline<T> on AsyncNotifier<T> {
  Stream<bool> get onlineChanges;

  StreamSubscription<bool>? _subscription;

  @override
  void onInitialize() {
    super.onInitialize();
    _subscription = onlineChanges.listen((isOnline) {
      if (isOnline && state.isError) refresh();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class _OnlineFutureNotifier extends TestFutureNotifier<int>
    with _RefreshWhenOnline<int> {
  _OnlineFutureNotifier(super.load, this.onlineChanges);

  @override
  final Stream<bool> onlineChanges;
}

class _OnlineStreamNotifier extends TestStreamNotifier<int>
    with _RefreshWhenOnline<int> {
  _OnlineStreamNotifier(super.open, this.onlineChanges);

  @override
  final Stream<bool> onlineChanges;
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  group('initial build', () {
    test('starts loading and builds in a microtask', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 1,
        loadingMessage: 'Loading',
      );
      addTearDown(notifier.dispose);

      expect(notifier.state, const AsyncLoading<int>('Loading'));
      expect(notifier.builds, 0);

      await pumpEventQueue();

      expect(notifier.builds, 1);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('waits for refresh when startInitialBuild is false', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(notifier.dispose);

      await pumpEventQueue();

      expect(notifier.state, const AsyncInitial<int>());
      expect(notifier.builds, 0);

      await notifier.refresh();

      expect(notifier.state, const AsyncData<int>(1));
    });

    test('keeps a custom loading state while it runs', () async {
      final Completer<int> result = Completer<int>();
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () => result.future,
        initialState: const AsyncLoading<int>('Restoring', 0.5),
      );
      addTearDown(notifier.dispose);

      await pumpEventQueue();

      expect(notifier.builds, 1);
      expect(notifier.state, const AsyncLoading<int>('Restoring', 0.5));

      result.complete(1);
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(1));
    });

    test('keeps initial data while it runs', () async {
      final Completer<int> result = Completer<int>();
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () => result.future,
        initialState: const AsyncData<int>(0),
      );
      addTearDown(notifier.dispose);

      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(0));

      result.complete(1);
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(1));
    });
  });

  group('onInitialize', () {
    test(
      'runs once, after construction and before the initial build',
      () async {
        final List<String> log = <String>[];
        final _OrderedNotifier notifier = _OrderedNotifier(log);
        addTearDown(notifier.dispose);

        expect(log, <String>['constructor body']);

        await pumpEventQueue();

        expect(log, <String>['constructor body', 'onInitialize', 'build']);
      },
    );

    test(
      'runs before the build of a refresh right after construction',
      () async {
        final List<String> log = <String>[];
        final _OrderedNotifier notifier = _OrderedNotifier(
          log,
          startInitialBuild: false,
        );
        addTearDown(notifier.dispose);

        await notifier.refresh();
        await pumpEventQueue();

        expect(log, <String>['constructor body', 'onInitialize', 'build']);
      },
    );

    test('runs without an initial build', () async {
      final List<String> log = <String>[];
      final _OrderedNotifier notifier = _OrderedNotifier(
        log,
        startInitialBuild: false,
      );
      addTearDown(notifier.dispose);

      await pumpEventQueue();

      expect(log, <String>['constructor body', 'onInitialize']);
      expect(notifier.state, const AsyncInitial<int>());
    });

    test('does not run after disposal', () async {
      final List<String> log = <String>[];

      _OrderedNotifier(log).dispose();
      await pumpEventQueue();

      expect(log, <String>['constructor body']);
    });

    test('a failure does not stop the initial build', () async {
      final List<String> log = <String>[];
      final List<Object> uncaught = <Object>[];
      late _OrderedNotifier notifier;

      runZonedGuarded(
        () => notifier = _OrderedNotifier(log, failToInitialize: true),
        (error, stackTrace) => uncaught.add(error),
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect(uncaught.single, isA<StateError>());
      expect(log, <String>['constructor body', 'onInitialize', 'build']);
      expect(notifier.state, const AsyncData<int>(1));
    });
  });

  group('disposal', () {
    test('drops the result of a running build', () async {
      final Completer<int> result = Completer<int>();
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () => result.future,
      );
      await pumpEventQueue();

      notifier.dispose();
      result.complete(1);
      await pumpEventQueue();

      expect(notifier.state, const AsyncLoading<int>());
    });

    test('makes every call that starts or stops a build do '
        'nothing', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 1,
      );
      await pumpEventQueue();

      notifier.dispose();
      await notifier.refresh();
      await notifier.rebuild();
      await notifier.invalidate();
      notifier
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(notifier.builds, 1);
    });
  });

  group('AsyncNotifier', () {
    test('is AsyncOperations', () {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 1,
      );
      addTearDown(notifier.dispose);

      expect(notifier, isA<AsyncOperations>());
    });

    test('a mixin on it works with FutureNotifier', () async {
      final StreamController<bool> online = StreamController<bool>.broadcast();
      addTearDown(online.close);
      bool isOffline = true;
      final _OnlineFutureNotifier notifier = _OnlineFutureNotifier(() async {
        if (isOffline) throw StateError('offline');
        return 1;
      }, online.stream);
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect(notifier.state.isError, isTrue);

      isOffline = false;
      online.add(true);
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(1));
    });

    test('a mixin on it works with StreamNotifier', () async {
      final StreamController<bool> online = StreamController<bool>.broadcast();
      addTearDown(online.close);
      bool isOffline = true;
      final _OnlineStreamNotifier notifier = _OnlineStreamNotifier(() {
        if (isOffline) return Stream<int>.error(StateError('offline'));
        return Stream<int>.value(1);
      }, online.stream);
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect(notifier.state.isError, isTrue);

      isOffline = false;
      online.add(true);
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(1));
    });
  });
}
