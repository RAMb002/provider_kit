import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:mutations/src/internal/observer_reporter.dart';
import 'package:test/test.dart';

import '../support/recording_observer.dart';
import '../support/test_error.dart';

void main() {
  group('ObserverReporter', () {
    const _FakeSource source = _FakeSource();
    const ObserverReporter<int> reporter = ObserverReporter<int>(source);

    test('reports each event with its source', () {
      final RecordingObserver observer = RecordingObserver().install();
      final StateChange<int> change = StateChange<int>(previous: 0, next: 1);
      final StateError error = StateError('Failed.');

      reporter.reportCreate();
      reporter.reportChange(change);
      reporter.reportError(error, StackTrace.current);
      reporter.reportDispose();

      expect(observer.created, <StateSource<Object?>>[source]);
      expect(observer.changes, <StateChange<Object?>>[change]);
      expect(observer.errors, <Object>[error]);
      expect(observer.disposed, <StateSource<Object?>>[source]);
    });

    test('reads the configured observer at each event', () {
      final RecordingObserver first = RecordingObserver().install();
      reporter.reportCreate();

      resetMutationsForTesting();
      final RecordingObserver second = RecordingObserver().install();
      reporter.reportDispose();

      expect(first.created, hasLength(1));
      expect(first.disposed, isEmpty);
      expect(second.created, isEmpty);
      expect(second.disposed, hasLength(1));
    });

    test('does nothing without an observer', () {
      reporter.reportCreate();
      reporter.reportChange(StateChange<int>(previous: 0, next: 1));
      reporter.reportError(StateError('Failed.'), StackTrace.current);
      reporter.reportDispose();
    });

    test('reports a throwing observer to the zone', () {
      final List<Object> zoneErrors = <Object>[];
      configureMutations(observer: const _ThrowingObserver());
      addTearDown(resetMutationsForTesting);

      runZonedGuarded(() {
        reporter.reportCreate();
        reporter.reportChange(StateChange<int>(previous: 0, next: 1));
        reporter.reportError(StateError('Failed.'), StackTrace.current);
        reporter.reportDispose();
      }, (Object error, StackTrace stackTrace) => zoneErrors.add(error));

      expect(zoneErrors, <Object>[
        _ThrowingObserver.error,
        _ThrowingObserver.error,
        _ThrowingObserver.error,
        _ThrowingObserver.error,
      ]);
    });
  });
}

final class _FakeSource implements StateSource<int> {
  const _FakeSource();

  @override
  int get state => 0;

  @override
  StateSubscription subscribe(StateSourceListener<int> listener) {
    return StateSubscription(() {});
  }
}

final class _ThrowingObserver extends StateObserver {
  const _ThrowingObserver();

  static const TestError error = TestError('Observer failed.');

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    throw error;
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    throw error;
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    throw _ThrowingObserver.error;
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    throw error;
  }
}
