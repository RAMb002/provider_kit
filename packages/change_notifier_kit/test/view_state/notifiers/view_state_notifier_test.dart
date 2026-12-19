// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shared/mocks/view_state_notifiers.dart';

class TestNotifier extends ViewStateNotifier<int> {
  TestNotifier(super.state);
}

class SpyObserver extends NotifierObserver {
  ViewState? capturedInitialState;

  @override
  void onCreate(NotifierBase notifier) {
    super.onCreate(notifier);
    capturedInitialState = (notifier as dynamic).state as ViewState?;
  }
}

void main() {
  group('ViewStateNotifier', () {
    test('initial state is set correctly', () {
      final notifier = TestNotifier(const InitialState<int>());
      expect(notifier.state, isA<InitialState<int>>());
    });

    test('can update to different ViewState types', () {
      final notifier = TestNotifier(const InitialState<int>());
      notifier.state = const LoadingState<int>();
      expect(notifier.state, isA<LoadingState<int>>());

      notifier.state = const DataState<int>(42);
      expect(notifier.state, isA<DataState<int>>());
      expect((notifier.state as DataState<int>).data, 42);

      final error = StateError('error');

      notifier.state = ErrorState<int>(error, StackTrace.current);
      expect(notifier.state, isA<ErrorState<int>>());

      notifier.state = const EmptyState<int>();
      expect(notifier.state, isA<EmptyState<int>>());
    });

    test('listeners are notified on state change', () {
      final notifier = TestNotifier(const InitialState<int>());
      int callCount = 0;
      notifier.addListener(() => callCount++);
      notifier.state = const DataState<int>(10);
      expect(callCount, 1);
    });

    test('data returns current data when state is DataState', () {
      final notifier = TestNotifier(const DataState<int>(42));

      expect(notifier.data, 42);
    });

    test('data throws StateError when state is not DataState', () {
      final states = <ViewState<int>>[
        const InitialState<int>(),
        const LoadingState<int>(),
        const EmptyState<int>(),
        ErrorState<int>(StateError('error'), StackTrace.empty),
      ];

      for (final state in states) {
        final notifier = TestNotifier(state);

        expect(
          () => notifier.data,
          throwsA(isA<StateError>()),
          reason: 'Expected StateError for ${state.runtimeType}',
        );
      }
    });
    test('data delegates to current state', () {
      final notifier = TestViewStateNotifier<String>(const DataState('hello'));

      expect(notifier.data, 'hello');
    });

    test('dataOrNull delegates to current state', () {
      final notifier = TestViewStateNotifier<String>(const DataState('hello'));

      expect(notifier.dataOrNull, 'hello');
    });

    test('observer captures the initial state on creation', () {
      final observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);

      const initialState = DataState<int>(42);
      final notifier = TestNotifier(initialState);

      addTearDown(() {
        notifier.dispose();
        ChangeNotifierKit.resetForTesting();
      });

      expect(observer.capturedInitialState, initialState);
    });
  });
}
