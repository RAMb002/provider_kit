import 'dart:async';

import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

/// A reference [StateSource] that follows every rule of the contract.
final class _Counter implements StateSource<int> {
  int _state = 0;
  final List<_Entry> _entries = <_Entry>[];

  @override
  int get state => _state;

  @override
  StateSubscription subscribe(StateSourceListener<int> listener) {
    final _Entry entry = _Entry(listener);
    _entries.add(entry);

    return StateSubscription(() {
      entry.isActive = false;
      _entries.remove(entry);
    });
  }

  void emit(int next) {
    _state = next;

    for (final _Entry entry in List<_Entry>.of(_entries)) {
      if (!entry.isActive) continue;

      try {
        entry.listener(next);
      } catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }
}

final class _Entry {
  _Entry(this.listener);

  final StateSourceListener<int> listener;
  bool isActive = true;
}

void main() {
  group('StateSource', () {
    late _Counter counter;

    setUp(() {
      counter = _Counter();
    });

    test('exposes the current state', () {
      expect(counter.state, 0);

      counter.emit(1);

      expect(counter.state, 1);
    });

    test('does not deliver the current state on subscribe', () {
      final List<int> received = <int>[];

      counter.subscribe(received.add);

      expect(received, isEmpty);
    });

    test('delivers each new state to every subscriber in order', () {
      final List<String> received = <String>[];
      counter.subscribe((int state) => received.add('first $state'));
      counter.subscribe((int state) => received.add('second $state'));

      counter.emit(1);
      counter.emit(2);

      expect(received, <String>['first 1', 'second 1', 'first 2', 'second 2']);
    });

    test('delivers a state equal to the previous one', () {
      final List<int> received = <int>[];
      counter.subscribe(received.add);

      counter.emit(0);

      expect(received, <int>[0]);
    });

    test('stops delivering after cancel', () {
      final List<int> received = <int>[];
      final StateSubscription subscription = counter.subscribe(received.add);

      counter.emit(1);
      subscription.cancel();
      counter.emit(2);

      expect(received, <int>[1]);
    });

    test('creates independent subscriptions for the same listener', () {
      final List<int> received = <int>[];
      final StateSubscription first = counter.subscribe(received.add);
      counter.subscribe(received.add);

      counter.emit(1);
      first.cancel();
      counter.emit(2);

      expect(received, <int>[1, 1, 2]);
    });

    group('during a notification', () {
      test('a listener cancelled by an earlier listener is not called', () {
        final List<String> received = <String>[];
        late final StateSubscription second;
        counter.subscribe((int state) {
          received.add('first $state');
          second.cancel();
        });
        second = counter.subscribe(
          (int state) => received.add('second $state'),
        );

        counter.emit(1);
        counter.emit(2);

        expect(received, <String>['first 1', 'first 2']);
      });

      test('a listener can cancel its own subscription', () {
        final List<int> received = <int>[];
        late final StateSubscription subscription;
        subscription = counter.subscribe((int state) {
          received.add(state);
          subscription.cancel();
        });

        counter.emit(1);
        counter.emit(2);

        expect(received, <int>[1]);
      });

      test('a new subscriber is called from the next change on', () {
        final List<String> received = <String>[];
        bool subscribed = false;
        counter.subscribe((int state) {
          received.add('first $state');
          if (subscribed) return;

          subscribed = true;
          counter.subscribe((int state) => received.add('late $state'));
        });

        counter.emit(1);
        counter.emit(2);

        expect(received, <String>['first 1', 'first 2', 'late 2']);
      });

      test('a throwing listener does not stop the others', () {
        final List<Object> errors = <Object>[];
        final List<int> received = <int>[];

        runZonedGuarded(() {
          counter.subscribe((int state) => throw StateError('listener'));
          counter.subscribe(received.add);

          counter.emit(1);
        }, (Object error, StackTrace stackTrace) => errors.add(error));

        expect(received, <int>[1]);
        expect(errors, <Matcher>[isStateError]);
      });
    });
  });
}
