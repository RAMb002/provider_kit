// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/flutter_errors.dart';
import '../helpers/spy_observer.dart';
import '../helpers/test_async_notifiers.dart';

class _ThrowingHookNotifier extends TestFutureNotifier<int> {
  _ThrowingHookNotifier(super.load);

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    throw StateError('hook failed');
  }
}

void main() {
  late SpyObserver observer;

  setUp(() {
    ChangeNotifierKit.resetForTesting();
    observer = SpyObserver();
    ChangeNotifierKit.configure(observer: observer);
  });

  group('FutureNotifier', () {
    test('a failure without data becomes an error that retries', () async {
      final StateError error = StateError('failed');
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => throw error,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      final AsyncError<int> state = notifier.state as AsyncError<int>;
      expect(state.error, same(error));
      expect(notifier.hookErrors, <Object>[error]);
      expect(observer.valuesOf('error'), <Object?>[error]);

      notifier.load = () async => 1;
      state.onRetry!();
      await pumpEventQueue();

      expect(notifier.state, const AsyncData<int>(1));
    });

    test(
      'a failure with data keeps the data and reaches the observer only',
      () async {
        final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
          () async => 1,
        );
        addTearDown(notifier.dispose);
        await pumpEventQueue();
        final StateError error = StateError('failed');
        notifier.load = () async => throw error;

        await expectLater(notifier.refresh(), throwsA(same(error)));

        expect(notifier.state, const AsyncData<int>(1));
        expect(notifier.hookErrors, isEmpty);
        expect(observer.valuesOf('error'), <Object?>[error]);
      },
    );

    test(
      'a refresh from the error state shows loading, then the error',
      () async {
        final StateError error = StateError('failed');
        final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
          () async => throw error,
          loadingMessage: 'Loading',
        );
        addTearDown(notifier.dispose);
        await pumpEventQueue();
        final List<AsyncState<int>> states = <AsyncState<int>>[];
        notifier.subscribe(states.add);

        await expectLater(notifier.refresh(), throwsA(same(error)));

        expect(states.first, const AsyncLoading<int>('Loading'));
        expect(states.last.isError, isTrue);
        expect(notifier.hookErrors, <Object>[error, error]);
        expect(observer.valuesOf('error'), <Object?>[error, error]);
      },
    );

    test('a failure after a rebuild becomes the error again', () async {
      final StateError error = StateError('failed');
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => throw error,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      await expectLater(notifier.rebuild(), throwsA(same(error)));

      expect(notifier.state.isError, isTrue);
      expect(notifier.hookErrors, <Object>[error, error]);
    });

    test('an error state set directly is not dispatched', () async {
      final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
        () async => 1,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      notifier.state = AsyncError<int>(StateError('set'), StackTrace.empty);

      expect(notifier.state.isError, isTrue);
      expect(notifier.hookErrors, isEmpty);
      expect(observer.valuesOf('error'), isEmpty);
    });

    test(
      'an onError failure is reported and the observer still runs',
      () async {
        final List<FlutterErrorDetails> errors = captureFlutterErrors();
        final StateError error = StateError('failed');
        final _ThrowingHookNotifier notifier = _ThrowingHookNotifier(
          () async => throw error,
        );
        addTearDown(notifier.dispose);
        await pumpEventQueue();

        expect(notifier.state.isError, isTrue);
        expect(observer.valuesOf('error'), <Object?>[error]);
        expect(errors.single.exception, isA<StateError>());
      },
    );

    test(
      'a listener that disposes on the error state stops the dispatch',
      () async {
        final StateError error = StateError('failed');
        final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
          () async => throw error,
        );
        notifier.subscribe((state) {
          if (state.isError) notifier.dispose();
        });
        await pumpEventQueue();

        expect(notifier.state.isError, isTrue);
        expect(notifier.hookErrors, isEmpty);
        expect(observer.valuesOf('error'), isEmpty);
      },
    );
  });

  group('StreamNotifier', () {
    test('an error before data becomes the error state', () async {
      final StateError error = StateError('failed');
      final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
        () => Stream<int>.error(error),
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect((notifier.state as AsyncError<int>).error, same(error));
      expect(notifier.hookErrors, <Object>[error]);
      expect(observer.valuesOf('error'), <Object?>[error]);
    });

    test(
      'an error after data keeps the data and reaches the observer only',
      () async {
        final StreamController<int> events = StreamController<int>();
        addTearDown(events.close);
        final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
          () => events.stream,
        );
        addTearDown(notifier.dispose);
        await pumpEventQueue();
        final StateError error = StateError('failed');

        events.add(1);
        events.addError(error);
        await pumpEventQueue();

        expect(notifier.state, const AsyncData<int>(1));
        expect(notifier.hookErrors, isEmpty);
        expect(observer.valuesOf('error'), <Object?>[error]);
      },
    );

    test('an error in the error state reaches the observer only', () async {
      final StreamController<int> events = StreamController<int>();
      addTearDown(events.close);
      final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
        () => events.stream,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();
      final StateError error = StateError('failed');

      events.addError(error);
      await pumpEventQueue();
      final AsyncState<int> errorState = notifier.state;
      events.addError(error);
      await pumpEventQueue();

      expect(notifier.state, same(errorState));
      expect(notifier.hookErrors, <Object>[error]);
      expect(observer.valuesOf('error'), <Object?>[error, error]);
    });

    test('a failing build becomes the error state', () async {
      final StateError error = StateError('failed');
      final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
        () => throw error,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();

      expect((notifier.state as AsyncError<int>).error, same(error));
      expect(notifier.hookErrors, <Object>[error]);
    });
  });
}
