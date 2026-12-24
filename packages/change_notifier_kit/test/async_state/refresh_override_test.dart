// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_async_notifiers.dart';

/// Does something of its own on every refresh.
mixin _CountsRefreshes<T> on AsyncNotifier<T> {
  int refreshes = 0;

  @override
  Future<void> refresh() async {
    refreshes++;
    await super.refresh();
  }
}

class _FutureNotifier = TestFutureNotifier<int> with _CountsRefreshes<int>;

class _StreamNotifier = TestStreamNotifier<int> with _CountsRefreshes<int>;

void _retry(AsyncNotifier<int> notifier) {
  (notifier.state as AsyncError<int>).onRetry!();
}

void main() {
  group('An overridden refresh', () {
    test('is used once by refresh, and still loads', () async {
      final _FutureNotifier notifier = _FutureNotifier(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();

      expect(notifier.refreshes, 1);
      expect(notifier.builds, 1);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('is not used by the initial build or rebuild', () async {
      final _FutureNotifier notifier = _FutureNotifier(() async => 1);
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      await notifier.rebuild();
      notifier
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(notifier.refreshes, 0);
      expect(notifier.builds, 3);
    });

    test('is used once by invalidate', () async {
      final _FutureNotifier notifier = _FutureNotifier(() async => 1);
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      notifier.load = () async => 2;
      await notifier.invalidate();

      expect(notifier.refreshes, 1);
      expect(notifier.builds, 2);
      expect(notifier.state, const AsyncData<int>(2));
    });

    test('is used by the retry of a failed build', () async {
      final _FutureNotifier notifier = _FutureNotifier(
        () async => throw StateError('offline'),
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      notifier.load = () async => 1;
      _retry(notifier);
      await pumpEventQueue();

      expect(notifier.refreshes, 1);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('is used by the retry of setError', () async {
      final _FutureNotifier notifier = _FutureNotifier(() async => 1);
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      notifier.setError(StateError('failed'), StackTrace.empty);
      _retry(notifier);
      await pumpEventQueue();

      expect(notifier.refreshes, 1);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('is used by the retry of a StreamNotifier', () async {
      final _StreamNotifier notifier = _StreamNotifier(
        () => Stream.error(StateError('offline')),
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      notifier.open = () => Stream.value(1);
      _retry(notifier);
      await pumpEventQueue();

      expect(notifier.refreshes, 1);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('is used by ensureLoaded', () async {
      final _FutureNotifier notifier = _FutureNotifier(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(notifier.dispose);

      expect(await notifier.ensureLoaded(), 1);
      expect(notifier.refreshes, 1);
      expect(notifier.builds, 1);
    });

    test('leaves no uncaught error when a retry fails again', () async {
      final List<Object> uncaught = [];
      late final _FutureNotifier notifier;

      await runZonedGuarded(() async {
        notifier = _FutureNotifier(() async => throw StateError('offline'));
        await pumpEventQueue();
        _retry(notifier);
        await pumpEventQueue();
        notifier.setError(StateError('failed'), StackTrace.empty);
        _retry(notifier);
        await pumpEventQueue();
      }, (error, _) => uncaught.add(error));
      addTearDown(notifier.dispose);

      expect(notifier.refreshes, 2);
      expect(notifier.builds, 3);
      expect(notifier.state, isA<AsyncError<int>>());
      expect(uncaught, isEmpty);
    });
  });
}
