// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/spy_observer.dart';
import '../helpers/test_async_notifiers.dart';

/// Creates a notifier that has finished its first build with [initial].
Future<TestFutureNotifier<int>> _loaded([int initial = 0]) async {
  final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
    () async => initial,
    loadingMessage: 'Loading',
  );
  addTearDown(notifier.dispose);
  await pumpEventQueue();
  return notifier;
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  group('state helpers', () {
    test('setInitial sets AsyncInitial', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      notifier.setInitial();

      expect(notifier.state, const AsyncInitial<int>());
    });

    test('setLoading uses the loading message by default', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      notifier.setLoading();
      expect(notifier.state, const AsyncLoading<int>('Loading'));

      notifier.setLoading(message: 'Saving', progress: 0.5);
      expect(notifier.state, const AsyncLoading<int>('Saving', 0.5));
    });

    test('setData sets AsyncData', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      notifier.setData(2);

      expect(notifier.state, const AsyncData<int>(2));
    });

    test('setError sets an error that retries, and dispatches it', () async {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final TestFutureNotifier<int> notifier = await _loaded();
      final StateError error = StateError('failed');

      notifier.setError(error, StackTrace.empty);

      final AsyncError<int> state = notifier.state as AsyncError<int>;
      expect(state.error, same(error));
      expect(notifier.hookErrors, <Object>[error]);
      expect(observer.valuesOf('error'), <Object?>[error]);

      notifier.load = () async => 3;
      state.onRetry!();
      await pumpEventQueue();

      expect(notifier.builds, 2);
      expect(notifier.state, const AsyncData<int>(3));
    });

    test('do nothing after disposal', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 0,
      );
      await pumpEventQueue();
      notifier.dispose();

      notifier.setInitial();
      notifier.setLoading();
      notifier.setData(1);
      notifier.setError(StateError('failed'), StackTrace.empty);

      expect(notifier.state, const AsyncData<int>(0));
      expect(notifier.hookErrors, isEmpty);
    });
  });

  group('state setter', () {
    test('sets the state and notifies the listeners', () async {
      final TestFutureNotifier<int> notifier = await _loaded();
      final List<AsyncState<int>> states = <AsyncState<int>>[];
      notifier.subscribe(states.add);

      notifier.state = const AsyncData<int>(5);

      expect(states, <AsyncState<int>>[const AsyncData<int>(5)]);
    });

    test('throws after disposal', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 0,
      )..dispose();

      expect(
        () => notifier.state = const AsyncData<int>(1),
        throwsFlutterError,
      );
    });

    test('is ignored inside an outdated build', () async {
      final Completer<void> gate = Completer<void>();
      late final TestFutureNotifier<int> notifier;
      notifier = TestFutureNotifier<int>(() async {
        if (notifier.builds == 1) {
          await gate.future;
          notifier.state = const AsyncData<int>(-1);
          notifier.setError(StateError('outdated'), StackTrace.empty);
        }
        return notifier.builds;
      });
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      await notifier.rebuild();
      gate.complete();
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(2));
      expect(notifier.hookErrors, isEmpty);
    });
  });

  group('token', () {
    test('stays current until the next build operation', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      final AsyncTaskToken token = notifier.token();

      expect(token.isOutdated, isFalse);
    });

    test('is outdated by every call that reloads or stops the '
        'notifier', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      final AsyncTaskToken beforeRefresh = notifier.token();
      await notifier.refresh();
      final AsyncTaskToken beforeRebuild = notifier.token();
      await notifier.rebuild();
      final AsyncTaskToken beforeInvalidate = notifier.token();
      await notifier.invalidate();
      final AsyncTaskToken beforeStop = notifier.token();
      notifier.stopBuild();
      final AsyncTaskToken beforeDispose = notifier.token();
      notifier.dispose();

      expect(beforeRefresh.isOutdated, isTrue);
      expect(beforeRebuild.isOutdated, isTrue);
      expect(beforeInvalidate.isOutdated, isTrue);
      expect(beforeStop.isOutdated, isTrue);
      expect(beforeDispose.isOutdated, isTrue);
    });
  });

  group('whenOutdated', () {
    test('completes when a running build is replaced', () async {
      final Completer<int> result = Completer<int>();
      bool isCancelled = false;
      late final TestFutureNotifier<int> notifier;
      notifier = TestFutureNotifier<int>(() {
        if (notifier.builds == 1) {
          notifier.whenOutdated.then((_) => isCancelled = true);
          return result.future;
        }
        return Future<int>.value(2);
      });
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect(isCancelled, isFalse);

      await notifier.rebuild();

      expect(isCancelled, isTrue);
      expect(notifier.state, const AsyncData<int>(2));
    });

    test('throws outside the build', () async {
      final TestFutureNotifier<int> notifier = await _loaded();

      expect(() => notifier.whenOutdated, throwsStateError);
    });
  });
}
