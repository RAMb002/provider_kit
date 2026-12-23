// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

/// A scope built like the ones of the framework packages.
class _Scope implements ResourceScope {
  final ResourceOwner _owner = ResourceOwner();

  @override
  void ownResource(void Function() dispose) {
    _owner.own(dispose, onDispose: (callback) => callback());
  }

  void dispose() => _owner.dispose();
}

class _Resource implements Disposable {
  _Resource([this._name = '', this._log]);

  final String _name;
  final List<String>? _log;

  int disposeCount = 0;

  @override
  void dispose() {
    disposeCount++;
    _log?.add(_name);
  }
}

/// Matches the error of a scope that is already disposed.
final Matcher _throwsDisposedScope = throwsA(
  isA<StateError>().having(
    (error) => error.message,
    'message',
    contains('after it has been disposed'),
  ),
);

void main() {
  late _Scope scope;

  setUp(() => scope = _Scope());

  group('Disposable.disposeWith', () {
    test('returns the resource with its own type', () {
      final _Resource resource = _Resource();

      final _Resource returned = resource.disposeWith(scope);

      expect(returned, same(resource));
    });

    test('disposes the resource once, together with its scope', () {
      final _Resource resource = _Resource().disposeWith(scope);
      expect(resource.disposeCount, 0);

      scope.dispose();
      scope.dispose();

      expect(resource.disposeCount, 1);
    });

    test('disposes resources in reverse order', () {
      final List<String> log = <String>[];
      _Resource('first', log).disposeWith(scope);
      _Resource('second', log).disposeWith(scope);

      scope.dispose();

      expect(log, ['second', 'first']);
    });

    test('disposes at once and throws when the scope is disposed', () {
      scope.dispose();
      final _Resource resource = _Resource();

      expect(() => resource.disposeWith(scope), _throwsDisposedScope);
      expect(resource.disposeCount, 1);
    });
  });

  group('StreamSubscription.disposeWith', () {
    test('cancels the subscription with its scope', () async {
      final StreamController<int> events = StreamController<int>();
      addTearDown(events.close);
      final List<int> received = <int>[];

      final StreamSubscription<int> subscription = events.stream.listen(
        received.add,
      );
      expect(subscription.disposeWith(scope), same(subscription));

      events.add(1);
      await pumpEventQueue();
      expect(events.hasListener, isTrue);

      scope.dispose();
      expect(events.hasListener, isFalse);

      events.add(2);
      await pumpEventQueue();
      expect(received, [1]);
    });

    test('does not wait for a slow cancellation', () {
      final StreamController<int> events = StreamController<int>(
        onCancel: () => Completer<void>().future,
      );
      events.stream.listen((_) {}).disposeWith(scope);
      final _Resource other = _Resource().disposeWith(scope);

      scope.dispose();

      expect(events.hasListener, isFalse);
      expect(other.disposeCount, 1);
    });

    test('cancels at once and throws when the scope is disposed', () {
      final StreamController<int> events = StreamController<int>();
      addTearDown(events.close);
      scope.dispose();

      expect(
        () => events.stream.listen((_) {}).disposeWith(scope),
        _throwsDisposedScope,
      );
      expect(events.hasListener, isFalse);
    });
  });

  group('Timer.disposeWith', () {
    test('cancels the timer with its scope', () {
      final Timer timer = Timer(const Duration(days: 1), () {});

      expect(timer.disposeWith(scope), same(timer));
      expect(timer.isActive, isTrue);

      scope.dispose();

      expect(timer.isActive, isFalse);
    });

    test('cancels at once and throws when the scope is disposed', () {
      final Timer timer = Timer(const Duration(days: 1), () {});
      scope.dispose();

      expect(() => timer.disposeWith(scope), _throwsDisposedScope);
      expect(timer.isActive, isFalse);
    });
  });
}
