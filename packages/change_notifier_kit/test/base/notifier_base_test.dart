// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/flutter_errors.dart';
import '../helpers/spy_observer.dart';
import '../helpers/test_notifiers.dart';

class _ProbeNotifier extends StateNotifier<int> {
  _ProbeNotifier(super.state);

  final List<String> hookCalls = <String>[];
  int? stateDuringOnChange;
  bool throwFromHooks = false;
  bool disposeFromHooks = false;

  @override
  void onChange(StateChange<int> change) {
    super.onChange(change);
    hookCalls.add('change $change');
    stateDuringOnChange = state;
    _runHookSideEffects();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    hookCalls.add('error $error');
    _runHookSideEffects();
  }

  void _runHookSideEffects() {
    if (disposeFromHooks) dispose();
    if (throwFromHooks) throw StateError('hook failed');
  }
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  group('lifecycle', () {
    test('is mounted until disposed', () {
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      expect(notifier.mounted, isTrue);

      notifier.dispose();

      expect(notifier.mounted, isFalse);
    });

    test('reports its creation and disposal to the observer', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);

      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      notifier.dispose();
      notifier.dispose();

      expect(observer.events, <ObservedEvent>[
        ('create', notifier, null),
        ('dispose', notifier, null),
      ]);
    });

    test('debugAssertNotDisposed passes while mounted', () {
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      addTearDown(notifier.dispose);

      expect(NotifierBase.debugAssertNotDisposed(notifier), isTrue);
    });

    test('debugAssertNotDisposed throws after disposal', () {
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0)
        ..dispose();

      expect(
        () => NotifierBase.debugAssertNotDisposed(notifier, 'load'),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('TestStateNotifier<int> was used after being disposed'),
              contains('Attempted operation: load'),
            ),
          ),
        ),
      );
      expect(
        () => NotifierBase.debugAssertNotDisposed(notifier),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.message,
            'message',
            isNot(contains('Attempted operation')),
          ),
        ),
      );
    });

    test('dispatching after disposal throws in debug mode', () {
      final _ProbeNotifier notifier = _ProbeNotifier(0)..dispose();

      expect(
        () => notifier.dispatchChange(
          const StateChange<int>(previous: 0, next: 1),
        ),
        throwsFlutterError,
      );
      expect(
        () => notifier.dispatchError(Exception(), StackTrace.empty),
        throwsFlutterError,
      );
      expect(
        () => notifier.dispatchErrorToObserver(Exception(), StackTrace.empty),
        throwsFlutterError,
      );
    });
  });

  group('subscribe', () {
    test('calls the listener with each new state until cancelled', () {
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      addTearDown(notifier.dispose);
      final List<int> states = <int>[];

      final StateSubscription subscription = notifier.subscribe(states.add);
      notifier.emit(1);
      notifier.emit(2);
      subscription.cancel();
      notifier.emit(3);

      expect(states, <int>[1, 2]);
    });

    test('can be cancelled after disposal', () {
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      final StateSubscription subscription = notifier.subscribe((_) {});

      notifier.dispose();

      expect(subscription.cancel, returnsNormally);
    });
  });

  group('dispatchChange', () {
    test('runs onChange before the update, then notifies the observer', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(1);
      addTearDown(notifier.dispose);

      notifier.state = 2;

      expect(notifier.hookCalls, <String>['change StateChange(1 -> 2)']);
      expect(notifier.stateDuringOnChange, 1);
      expect(observer.valuesOf('change'), <Object?>[
        const StateChange<int>(previous: 1, next: 2),
      ]);
    });

    test('reports an onChange failure and still applies the change', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(1)..throwFromHooks = true;
      addTearDown(notifier.dispose);

      notifier.state = 2;

      expect(notifier.state, 2);
      expect(observer.valuesOf('change'), hasLength(1));
      expect(observer.valuesOf('error'), isEmpty);
      expect(errors.single.exception, isA<StateError>());
      expect(errors.single.library, 'change_notifier_kit');
      expect(
        errors.single.context.toString(),
        contains('While running onChange of _ProbeNotifier'),
      );
    });

    test('stops when onChange disposes the notifier', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(1)
        ..disposeFromHooks = true;
      int notifications = 0;
      notifier.addListener(() => notifications++);

      notifier.state = 2;

      expect(notifier.state, 1);
      expect(notifications, 0);
      expect(observer.valuesOf('change'), isEmpty);
    });

    test('reports an observer failure without throwing', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      ChangeNotifierKit.configure(observer: ThrowingObserver('change'));
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(1);
      addTearDown(notifier.dispose);

      notifier.emit(2);

      expect(notifier.state, 2);
      expect(
        errors.single.context.toString(),
        contains('While notifying the observer of onChange'),
      );
    });
  });

  group('dispatchError', () {
    test('runs onError, then notifies the observer', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(0);
      addTearDown(notifier.dispose);
      final Exception error = Exception('failed');

      notifier.dispatchError(error, StackTrace.empty);

      expect(notifier.hookCalls, <String>['error $error']);
      expect(observer.valuesOf('error'), <Object?>[error]);
    });

    test('reports an onError failure and still notifies the observer', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(0)..throwFromHooks = true;
      addTearDown(notifier.dispose);
      final Exception error = Exception('failed');

      notifier.dispatchError(error, StackTrace.empty);

      expect(observer.valuesOf('error'), <Object?>[error]);
      expect(
        errors.single.context.toString(),
        contains('While running onError of _ProbeNotifier'),
      );
    });

    test('skips the observer when onError disposes the notifier', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(0)
        ..disposeFromHooks = true;

      notifier.dispatchError(Exception('failed'), StackTrace.empty);

      expect(notifier.mounted, isFalse);
      expect(observer.valuesOf('error'), isEmpty);
    });

    test('dispatchErrorToObserver skips onError', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final _ProbeNotifier notifier = _ProbeNotifier(0);
      addTearDown(notifier.dispose);
      final Exception error = Exception('failed');

      notifier.dispatchErrorToObserver(error, StackTrace.empty);

      expect(notifier.hookCalls, isEmpty);
      expect(observer.valuesOf('error'), <Object?>[error]);
    });

    test('reports an observer failure without throwing', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      ChangeNotifierKit.configure(observer: ThrowingObserver('error'));
      final _ProbeNotifier notifier = _ProbeNotifier(0);
      addTearDown(notifier.dispose);

      notifier.dispatchError(Exception('failed'), StackTrace.empty);

      expect(
        errors.single.context.toString(),
        contains('While notifying the observer of onError'),
      );
    });
  });

  group('observer failures', () {
    test('a failing onCreate does not stop construction', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      ChangeNotifierKit.configure(observer: ThrowingObserver('create'));

      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
      addTearDown(notifier.dispose);

      expect(notifier.mounted, isTrue);
      expect(
        errors.single.context.toString(),
        contains('While notifying the observer of onCreate'),
      );
    });

    test('a failing onDispose does not stop disposal', () {
      final List<FlutterErrorDetails> errors = captureFlutterErrors();
      ChangeNotifierKit.configure(observer: ThrowingObserver('dispose'));
      final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);

      notifier.dispose();

      expect(notifier.mounted, isFalse);
      expect(() => notifier.addListener(() {}), throwsStateError);
      expect(
        errors.single.context.toString(),
        contains('While notifying the observer of onDispose'),
      );
    });
  });
}
