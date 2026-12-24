import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/controlled_builds.dart';
import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Tests [AsyncOperations.combine].
void main() {
  group('AsyncOperations.combine', () {
    late List<String> calls;

    /// Creates operations named [name] that record their calls in [calls].
    _ControlledOperations operations(String name) {
      return _ControlledOperations(name, calls);
    }

    /// Whether [future] has completed, after pending microtasks have run.
    Future<bool> hasCompleted(Future<void> future) async {
      bool completed = false;
      future.then<void>(
        (void _) => completed = true,
        onError: (Object _) => completed = true,
      );
      await pumpEventQueue();
      return completed;
    }

    setUp(() => calls = <String>[]);

    for (final _Method method in _Method.values) {
      group(method.name, () {
        test('starts every operation together, in order', () {
          final _ControlledOperations a = operations('a');
          final _ControlledOperations b = operations('b');
          final AsyncOperations combined = AsyncOperations.combine(
            <AsyncOperations>[a, b],
          );

          method.call(combined).ignore();

          expect(calls, <String>['a.${method.name}', 'b.${method.name}']);
        });

        test('completes only after every operation completes', () async {
          final _ControlledOperations a = operations('a');
          final _ControlledOperations b = operations('b');
          final Future<void> result = method.call(
            AsyncOperations.combine(<AsyncOperations>[a, b]),
          );

          a.complete();
          expect(await hasCompleted(result), isFalse);

          b.complete();
          expect(await hasCompleted(result), isTrue);
        });

        test('fails with the first failure in list order', () async {
          final _ControlledOperations a = operations('a');
          final _ControlledOperations b = operations('b');
          final Future<void> result = method.call(
            AsyncOperations.combine(<AsyncOperations>[a, b]),
          );

          // The later operation fails first, but the earlier one still wins.
          b.fail(const TestError('b'));
          a.fail(const TestError('a'));

          await expectLater(result, throwsA(const TestError('a')));
        });

        test('keeps the original stack trace of the failure', () async {
          final _ControlledOperations a = operations('a');
          final StackTrace stackTrace = StackTrace.current;
          final Future<void> result = method.call(
            AsyncOperations.combine(<AsyncOperations>[a]),
          );

          a.fail(const TestError('a'), stackTrace);

          StackTrace? thrownStackTrace;
          try {
            await result;
          } on TestError catch (_, stackTrace) {
            thrownStackTrace = stackTrace;
          }
          expect(thrownStackTrace, same(stackTrace));
        });

        test('waits for every operation before failing', () async {
          final _ControlledOperations a = operations('a');
          final _ControlledOperations b = operations('b');
          final Future<void> result = method.call(
            AsyncOperations.combine(<AsyncOperations>[a, b]),
          );

          a.fail(const TestError('a'));
          expect(await hasCompleted(result), isFalse);

          b.complete();
          await expectLater(result, throwsA(const TestError('a')));
        });

        test('still starts later operations when one throws at once', () async {
          final _ControlledOperations a = operations('a')
            ..throwsAtOnce = const TestError('a');
          final _ControlledOperations b = operations('b');
          final Future<void> result = method.call(
            AsyncOperations.combine(<AsyncOperations>[a, b]),
          );

          expect(calls, <String>['a.${method.name}', 'b.${method.name}']);

          b.complete();
          await expectLater(result, throwsA(const TestError('a')));
        });

        test('completes when the list is empty', () async {
          await method.call(AsyncOperations.combine(const <AsyncOperations>[]));
        });
      });
    }

    test('startBuild starts every operation, in order', () {
      AsyncOperations.combine(<AsyncOperations>[
        operations('a'),
        operations('b'),
      ]).startBuild();

      expect(calls, <String>['a.startBuild', 'b.startBuild']);
    });

    test('stopBuild stops every operation, in order', () {
      AsyncOperations.combine(<AsyncOperations>[
        operations('a'),
        operations('b'),
      ]).stopBuild();

      expect(calls, <String>['a.stopBuild', 'b.stopBuild']);
    });

    test('startBuild and stopBuild do nothing when the list is empty', () {
      AsyncOperations.combine(const <AsyncOperations>[])
        ..startBuild()
        ..stopBuild();

      expect(calls, isEmpty);
    });

    test('copies the operations it combines', () {
      final List<AsyncOperations> source = <AsyncOperations>[operations('a')];
      final AsyncOperations combined = AsyncOperations.combine(source);

      source.add(operations('b'));
      combined.stopBuild();

      expect(calls, <String>['a.stopBuild']);
    });

    test('can be combined again', () {
      final AsyncOperations inner = AsyncOperations.combine(<AsyncOperations>[
        operations('a'),
        operations('b'),
      ]);

      AsyncOperations.combine(<AsyncOperations>[inner, operations('c')])
          .stopBuild();

      expect(calls, <String>['a.stopBuild', 'b.stopBuild', 'c.stopBuild']);
    });

    group('with tasks', () {
      late TestOwner<int> firstOwner;
      late TestOwner<String> secondOwner;
      late ControlledBuilds<int> firstBuilds;
      late ControlledBuilds<String> secondBuilds;
      late FutureTask<int> firstTask;
      late FutureTask<String> secondTask;
      late AsyncOperations combined;

      setUp(() async {
        firstOwner = TestOwner<int>(const AsyncLoading<int>());
        secondOwner = TestOwner<String>(const AsyncLoading<String>());
        firstBuilds = ControlledBuilds<int>();
        secondBuilds = ControlledBuilds<String>();

        firstTask = FutureTask<int>(
          build: firstBuilds.call,
          getState: firstOwner.getState,
          setState: firstOwner.setState,
        )..startBuild();
        secondTask = FutureTask<String>(
          build: secondBuilds.call,
          getState: secondOwner.getState,
          setState: secondOwner.setState,
        )..startBuild();
        combined = AsyncOperations.combine(<AsyncOperations>[
          firstTask,
          secondTask,
        ]);

        await pumpEventQueue();
        firstBuilds.last.complete(1);
        secondBuilds.last.complete('a');
        await pumpEventQueue();
      });

      tearDown(() {
        firstTask.dispose();
        secondTask.dispose();
      });

      test('refresh reloads every task', () async {
        final Future<void> refresh = combined.refresh();
        await pumpEventQueue();

        firstBuilds.last.complete(2);
        secondBuilds.last.complete('b');
        await refresh;

        expect(firstOwner.state, const AsyncData<int>(2));
        expect(secondOwner.state, const AsyncData<String>('b'));
      });

      test('rebuild reloads every task from a loading state', () async {
        final Future<void> rebuild = combined.rebuild();
        await pumpEventQueue();

        expect(firstOwner.state, const AsyncLoading<int>());
        expect(secondOwner.state, const AsyncLoading<String>());

        firstBuilds.last.complete(2);
        secondBuilds.last.complete('b');
        await rebuild;

        expect(firstOwner.state, const AsyncData<int>(2));
        expect(secondOwner.state, const AsyncData<String>('b'));
      });

      test('invalidate replaces every running build', () async {
        final Future<void> refresh = combined.refresh();
        await pumpEventQueue();

        final Future<void> invalidate = combined.invalidate();
        firstBuilds.last.complete(2);
        secondBuilds.last.complete('b');
        await pumpEventQueue();
        firstBuilds.last.complete(3);
        secondBuilds.last.complete('c');
        await Future.wait(<Future<void>>[refresh, invalidate]);

        expect(firstOwner.state, const AsyncData<int>(3));
        expect(secondOwner.state, const AsyncData<String>('c'));
        expect(firstOwner.published, isNot(contains(const AsyncData<int>(2))));
      });

      test('startBuild loads every task again after stopBuild', () async {
        combined
          ..stopBuild()
          ..startBuild();
        await pumpEventQueue();
        firstBuilds.last.complete(2);
        secondBuilds.last.complete('b');
        await pumpEventQueue();

        expect(firstOwner.state, const AsyncData<int>(2));
        expect(secondOwner.state, const AsyncData<String>('b'));
      });

      test('stopBuild ignores every running build', () async {
        final Future<void> refresh = combined.refresh();
        await pumpEventQueue();

        combined.stopBuild();
        firstBuilds.last.complete(2);
        secondBuilds.last.complete('b');
        await refresh;

        expect(firstOwner.state, const AsyncData<int>(1));
        expect(secondOwner.state, const AsyncData<String>('a'));
      });

      test('a failed refresh keeps the data of every task', () async {
        final Future<void> refresh = combined.refresh();
        await pumpEventQueue();

        firstBuilds.last.completeError(const TestError('first'));
        secondBuilds.last.complete('b');

        await expectLater(refresh, throwsA(const TestError('first')));
        expect(firstOwner.state, const AsyncData<int>(1));
        expect(secondOwner.state, const AsyncData<String>('b'));
      });
    });
  });
}

/// The combined methods that return a future.
enum _Method {
  refresh,
  invalidate,
  rebuild;

  Future<void> call(AsyncOperations operations) {
    return switch (this) {
      _Method.refresh => operations.refresh(),
      _Method.invalidate => operations.invalidate(),
      _Method.rebuild => operations.rebuild(),
    };
  }
}

/// Operations whose futures the test completes manually.
final class _ControlledOperations implements AsyncOperations {
  _ControlledOperations(this._name, this._calls);

  final String _name;
  final List<String> _calls;
  final Completer<void> _completer = Completer<void>();

  /// When set, the next call throws this error before returning a future.
  Object? throwsAtOnce;

  void complete() => _completer.complete();

  void fail(Object error, [StackTrace? stackTrace]) {
    _completer.completeError(error, stackTrace);
  }

  @override
  Future<void> refresh() => _start('refresh');

  @override
  Future<void> rebuild() => _start('rebuild');

  @override
  Future<void> invalidate() => _start('invalidate');

  @override
  void startBuild() => _calls.add('$_name.startBuild');

  @override
  void stopBuild() => _calls.add('$_name.stopBuild');

  Future<void> _start(String method) {
    _calls.add('$_name.$method');

    final Object? error = throwsAtOnce;
    if (error != null) throw error;

    return _completer.future;
  }
}
