// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/src/core/change_notifier_kit_core.dart';
import 'package:change_notifier_kit/src/mutation/mutation.dart';
import 'package:change_notifier_kit/src/observer/change.dart';
import 'package:change_notifier_kit/src/observer/notifier_observer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MutationGroup', () {
    setUp(() {
      ChangeNotifierKit.resetForTesting();
    });
    group('construction', () {
      test('creates with no keep-alive states by default', () {
        final group = MutationGroup<int>();

        final mutation = group('key');

        expect(mutation.isIdle, isTrue);

        group.dispose();
      });

      test('copies the keepAliveStates set', () async {
        final keepAliveStates = <KeepAliveState>{};

        final group = MutationGroup<int>(keepAliveStates: keepAliveStates);
        addTearDown(group.dispose);

        // Modify the original set after group construction.
        keepAliveStates.add(KeepAliveState.success);

        final mutation = group('key');

        final result = await mutation.run(() async => 42);

        expect(result, isA<MutationSucceeded<int>>());

        await Future<void>.delayed(Duration.zero);

        // The group copied the initially empty set, so success isn't retained.
        expect(mutation.mounted, isFalse);
      });
    });

    group('key lookup', () {
      test('creates a mutation for a new key', () {
        final group = MutationGroup<int>();

        final mutation = group('todo_1');

        expect(mutation, isA<Mutation<int>>());
        expect(mutation.isIdle, isTrue);

        group.dispose();
      });

      test('returns the same mutation instance for the same key', () {
        final group = MutationGroup<int>();

        final first = group('todo_1');
        final second = group('todo_1');

        expect(identical(first, second), isTrue);

        group.dispose();
      });

      test('different keys return independent mutations', () {
        final group = MutationGroup<int>();

        final first = group('todo_1');
        final second = group('todo_2');

        expect(identical(first, second), isFalse);

        group.dispose();
      });
      test('different groups with same key are independent', () {
        final group1 = MutationGroup<int>();
        final group2 = MutationGroup<int>();

        final m1 = group1('key');
        final m2 = group2('key');

        expect(identical(m1, m2), isFalse);

        group1.dispose();
        group2.dispose();
      });
      test('supports non-string keys', () {
        final group = MutationGroup<int>();

        final first = group(1);
        final second = group(2);

        expect(identical(first, second), isFalse);
        expect(identical(group(1), first), isTrue);

        group.dispose();
      });

      test(
        'key lookup creates a new mutation after the previous one was disposed',
        () {
          final group = MutationGroup<int>();

          final first = group('key');

          group.dispose('key');

          expect(first.mounted, isFalse);

          final second = group('key');

          expect(identical(first, second), isFalse);
          expect(second.mounted, isTrue);

          group.dispose();
        },
      );
    });

    group('automatic disposal', () {
      test('idle mutation stays alive while observed', () async {
        final group = MutationGroup<int>();
        final mutation = group('key');

        void listener() {}

        mutation.addListener(listener);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isTrue);

        mutation.removeListener(listener);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test('loading mutation remains alive without listeners', () async {
        final group = MutationGroup<int>();
        final completer = Completer<int>();

        final mutation = group('key');

        final future = mutation.run(() => completer.future);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isTrue);
        expect(mutation.isLoading, isTrue);

        completer.complete(42);

        final result = await future;

        expect(result, isA<MutationSucceeded<int>>());
        expect((result as MutationSucceeded<int>).data, 42);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test('success mutation is automatically disposed by default', () async {
        final group = MutationGroup<int>();
        final mutation = group('key');

        await mutation.run(() async => 42);

        expect(mutation.isSuccess, isTrue);
        expect(mutation.mounted, isTrue);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test(
        'resetting a kept-alive success mutation schedules automatic disposal',
        () async {
          final group = MutationGroup<int>(
            keepAliveStates: {KeepAliveState.success},
          );
          addTearDown(group.dispose);

          final mutation = group('key');

          await mutation.run(() async => 42);

          // The successful state is retained by the keep-alive policy.
          expect(mutation.isSuccess, isTrue);
          expect(mutation.mounted, isTrue);

          // Reset changes SuccessState to IdleState.
          mutation.reset();

          expect(mutation.isIdle, isTrue);

          // Disposal is scheduled, not performed synchronously.
          expect(mutation.mounted, isTrue);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isFalse);

          // The disposed mutation must also be removed from the cache.
          final replacement = group('key');

          expect(identical(replacement, mutation), isFalse);
          expect(replacement.mounted, isTrue);
        },
      );

      test('error mutation is automatically disposed by default', () async {
        final group = MutationGroup<int>();
        final mutation = group('key');

        await mutation.run(() async {
          throw StateError('failure');
        });

        expect(mutation.isError, isTrue);
        expect(mutation.mounted, isTrue);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test(
        'mutation disposed after last listener removal is replaced on next lookup',
        () async {
          final group = MutationGroup<int>();
          final first = group('key');

          void listener() {}

          first.addListener(listener);
          first.removeListener(listener);

          await Future<void>.delayed(Duration.zero);

          expect(first.mounted, isFalse);

          final second = group('key');
          expect(identical(first, second), isFalse);
          expect(second.mounted, isTrue);
          expect(second.isIdle, isTrue);

          group.dispose();
        },
      );
      test('adding a listener prevents automatic disposal', () async {
        final group = MutationGroup<int>();
        final mutation = group('key');

        void listener() {}

        mutation.addListener(listener);

        await mutation.run(() async => 42);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isTrue);

        mutation.removeListener(listener);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test(
        're-adding a listener before queued disposal keeps mutation alive',
        () async {
          final group = MutationGroup<int>();
          final mutation = group('key');

          void listener() {}

          mutation.addListener(listener);
          mutation.removeListener(listener);

          // Re-add before the scheduled microtask gets a chance to dispose it.
          mutation.addListener(listener);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isTrue);

          mutation.removeListener(listener);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isFalse);

          group.dispose();
        },
      );

      test(
        'adding a listener after success cancels pending auto-disposal',
        () async {
          final group = MutationGroup<int>();
          final mutation = group('key');

          await mutation.run(() async => 42);

          void listener() {}

          mutation.addListener(listener);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isTrue);
          expect(group('key'), same(mutation));

          mutation.removeListener(listener);
          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isFalse);

          group.dispose();
        },
      );

      test(
        'group disposal safely handles a pending auto-dispose callback',
        () async {
          final group = MutationGroup<int>();
          final mutation = group('key');

          await mutation.run(() async => 42);

          expect(mutation.mounted, isTrue);

          group.dispose();

          expect(mutation.mounted, isFalse);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isFalse);
        },
      );
    });

    group('keepAliveStates', () {
      test('keeps successful mutation alive when configured', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.success},
        );

        final mutation = group('key');

        await mutation.run(() async => 42);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isTrue);
        expect(group('key'), same(mutation));
        expect(mutation.data, 42);

        group.dispose();
      });

      test('keeps error mutation alive when configured', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.error},
        );

        final mutation = group('key');

        await mutation.run(() async {
          throw StateError('failure');
        });

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isTrue);
        expect(group('key'), same(mutation));

        group.dispose();
      });

      test('keeping success does not keep error alive', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.success},
        );

        final mutation = group('key');

        await mutation.run(() async {
          throw StateError('failure');
        });

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test('keeping error does not keep success alive', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.error},
        );

        final mutation = group('key');

        await mutation.run(() async => 42);

        await Future<void>.delayed(Duration.zero);

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test(
        'keeping both success and error alive preserves both states',
        () async {
          final group = MutationGroup<int>(
            keepAliveStates: {KeepAliveState.success, KeepAliveState.error},
          );

          final successMutation = group('success');
          await successMutation.run(() async => 42);

          final errorMutation = group('error');

          await errorMutation.run(() async {
            throw StateError('failure');
          });

          await Future<void>.delayed(Duration.zero);

          expect(successMutation.mounted, isTrue);
          expect(errorMutation.mounted, isTrue);

          expect(group('success'), same(successMutation));
          expect(group('error'), same(errorMutation));

          group.dispose();
        },
      );
    });

    group('disposeKey', () {
      test('does nothing when key does not exist', () {
        final group = MutationGroup<int>();

        expect(() => group.dispose('missing'), returnsNormally);

        group.dispose();
      });

      test('force disposes an idle mutation', () {
        final group = MutationGroup<int>();
        final mutation = group('key');

        // Ensure the mutation is still mounted when forced.
        void listener() {}

        mutation.addListener(listener);

        group.dispose('key');

        expect(mutation.mounted, isFalse);

        mutation.removeListener(listener);

        group.dispose();
      });

      test(
        'force disposes a successful mutation even if keep-alive is enabled',
        () async {
          final group = MutationGroup<int>(
            keepAliveStates: {KeepAliveState.success},
          );

          final mutation = group('key');

          await mutation.run(() async => 42);

          expect(mutation.mounted, isTrue);

          group.dispose('key');

          expect(mutation.mounted, isFalse);

          group.dispose();
        },
      );

      test(
        'force disposes an error mutation even if keep-alive is enabled',
        () async {
          final group = MutationGroup<int>(
            keepAliveStates: {KeepAliveState.error},
          );

          final mutation = group('key');

          await mutation.run(() async {
            throw StateError('failure');
          });

          expect(mutation.mounted, isTrue);

          group.dispose('key');

          expect(mutation.mounted, isFalse);

          group.dispose();
        },
      );

      test('force disposes a loading mutation', () async {
        final group = MutationGroup<int>();
        final completer = Completer<int>();

        final mutation = group('key');
        final future = mutation.run(() => completer.future);

        expect(mutation.isLoading, isTrue);
        expect(mutation.mounted, isTrue);

        group.dispose('key');

        expect(mutation.mounted, isFalse);

        completer.complete(42);

        final result = await future;

        expect(result, isA<MutationIgnored<int>>());
        expect(
          (result as MutationIgnored<int>).reason,
          MutationIgnoreReason.disposed,
        );

        expect(mutation.mounted, isFalse);

        group.dispose();
      });

      test('disposed key is removed from cache', () {
        final group = MutationGroup<int>();
        final first = group('key');

        group.dispose('key');

        final second = group('key');

        expect(identical(first, second), isFalse);

        group.dispose();
      });
      test(
        'disposing an old mutation does not affect a new mutation for the same key',
        () async {
          final group = MutationGroup<int>();

          final first = group('key');
          group.dispose('key');

          final second = group('key');

          expect(first.mounted, isFalse);
          expect(second.mounted, isTrue);

          await second.run(() async => 42);

          expect(second.data, 42);
          expect(second.isSuccess, isTrue);

          group.dispose();
        },
      );

      test('disposing a mutation directly removes it from the group cache', () {
        final group = MutationGroup<int>();

        final first = group('key');

        expect(first.mounted, isTrue);

        first.dispose();

        expect(first.mounted, isFalse);

        final second = group('key');

        expect(identical(first, second), isFalse);
        expect(second.mounted, isTrue);

        group.dispose();
      });
    });

    group('dispose', () {
      test('disposes all cached mutations', () {
        final group = MutationGroup<int>();

        final first = group('one');
        final second = group('two');
        final third = group('three');

        void listener() {}

        first.addListener(listener);
        second.addListener(listener);
        third.addListener(listener);

        group.dispose();

        expect(first.mounted, isFalse);
        expect(second.mounted, isFalse);
        expect(third.mounted, isFalse);
      });

      test('disposes loading mutations immediately', () async {
        final group = MutationGroup<int>();
        final completer = Completer<int>();

        final mutation = group('key');

        final future = mutation.run(() => completer.future);

        expect(mutation.isLoading, isTrue);

        group.dispose();

        expect(mutation.mounted, isFalse);

        completer.complete(42);

        final result = await future;

        expect(result, isA<MutationIgnored<int>>());
        expect(
          (result as MutationIgnored<int>).reason,
          MutationIgnoreReason.disposed,
        );

        expect(mutation.mounted, isFalse);
      });

      test('clears cache', () {
        final group = MutationGroup<int>();

        final first = group('key');

        void listener() {}

        first.addListener(listener);

        group.dispose();

        final second = group('key');

        expect(identical(first, second), isFalse);

        group.dispose();
      });

      test('can be disposed when empty', () {
        final group = MutationGroup<int>();

        expect(() => group.dispose(), returnsNormally);
        expect(() => group.dispose(), returnsNormally);
      });
    });

    group('independent keyed state', () {
      test('different keys maintain completely independent states', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.success, KeepAliveState.error},
        );

        final first = group('one');
        final second = group('two');
        final third = group('three');

        final secondCompleter = Completer<int>();

        await first.run(() async => 1);

        final secondFuture = second.run(() => secondCompleter.future);

        await third.run(() async {
          throw StateError('third failed');
        });

        expect(first.isSuccess, isTrue);
        expect(first.data, 1);

        expect(second.isLoading, isTrue);
        expect(() => second.data, throwsA(isA<StateError>()));
        expect(second.dataOrNull, isNull);

        expect(third.isError, isTrue);

        secondCompleter.complete(2);

        await secondFuture;

        expect(second.isSuccess, isTrue);
        expect(second.data, 2);

        group.dispose();
      });
      test('same key preserves state while mutation remains cached', () async {
        final group = MutationGroup<int>(
          keepAliveStates: {KeepAliveState.success},
        );

        final first = group('key');

        await first.run(() async => 99);

        final second = group('key');

        expect(identical(first, second), isTrue);
        expect(second.isSuccess, isTrue);
        expect(second.data, 99);

        group.dispose();
      });
    });

    group('concurrency configuration', () {
      test('uses parallel by default', () async {
        final group = MutationGroup<int>();
        addTearDown(group.dispose);

        final mutation = group('key');

        final firstCompleter = Completer<int>();
        final secondCompleter = Completer<int>();

        final firstFuture = mutation.run(() => firstCompleter.future);
        final secondFuture = mutation.run(() => secondCompleter.future);

        secondCompleter.complete(2);

        final secondResult = await secondFuture;
        expect(secondResult, isA<MutationSucceeded<int>>());

        firstCompleter.complete(1);

        final firstResult = await firstFuture;
        expect(firstResult, isA<MutationSucceeded<int>>());

        // The last execution to complete publishes the final state.
        expect(mutation.data, 1);
      });

      test('inherits ChangeNotifierKit default concurrency', () async {
        ChangeNotifierKit.configure(
          mutationConcurrency: MutationConcurrency.ignoreIfBusy,
        );

        final group = MutationGroup<int>();
        addTearDown(group.dispose);

        final mutation = group('key');
        final completer = Completer<int>();

        final firstFuture = mutation.run(() => completer.future);

        var secondExecutionStarted = false;

        final secondResult = await mutation.run(() {
          secondExecutionStarted = true;
          return Future<int>.value(2);
        });

        expect(secondExecutionStarted, isFalse);
        expect(secondResult, isA<MutationIgnored<int>>());
        expect(
          (secondResult as MutationIgnored<int>).reason,
          MutationIgnoreReason.busy,
        );

        completer.complete(1);

        expect(await firstFuture, isA<MutationSucceeded<int>>());
      });

      test(
        'explicit group concurrency overrides ChangeNotifierKit default',
        () async {
          ChangeNotifierKit.configure(
            mutationConcurrency: MutationConcurrency.ignoreIfBusy,
          );

          final group = MutationGroup<int>(
            concurrency: MutationConcurrency.queue,
          );
          addTearDown(group.dispose);

          final mutation = group('key');

          final firstCompleter = Completer<int>();
          final secondCompleter = Completer<int>();

          final started = <int>[];

          final firstFuture = mutation.run(() {
            started.add(1);
            return firstCompleter.future;
          });

          final secondFuture = mutation.run(() {
            started.add(2);
            return secondCompleter.future;
          });

          expect(started, [1]);

          firstCompleter.complete(1);

          expect(await firstFuture, isA<MutationSucceeded<int>>());
          expect(started, [1, 2]);

          secondCompleter.complete(2);

          final secondResult = await secondFuture;
          expect(secondResult, isA<MutationSucceeded<int>>());
          expect((secondResult as MutationSucceeded<int>).data, 2);
        },
      );

      test('concurrency policies are independent for different keys', () async {
        final group = MutationGroup<int>(
          concurrency: MutationConcurrency.ignoreIfBusy,
        );
        addTearDown(group.dispose);

        final firstMutation = group('first');
        final secondMutation = group('second');

        final firstCompleter = Completer<int>();

        final firstFuture = firstMutation.run(() => firstCompleter.future);

        var secondExecutionStarted = false;

        final secondResult = await secondMutation.run(() {
          secondExecutionStarted = true;
          return Future<int>.value(2);
        });

        expect(secondExecutionStarted, isTrue);
        expect(secondResult, isA<MutationSucceeded<int>>());
        expect((secondResult as MutationSucceeded<int>).data, 2);

        firstCompleter.complete(1);

        expect(await firstFuture, isA<MutationSucceeded<int>>());
      });

      test(
        'keeps queued executions alive until the queue is completed',
        () async {
          final group = MutationGroup<int>(
            concurrency: MutationConcurrency.queue,
          );
          addTearDown(group.dispose);

          final mutation = group('key');

          final firstCompleter = Completer<int>();
          final secondCompleter = Completer<int>();

          final started = <int>[];

          final firstFuture = mutation.run(() {
            started.add(1);
            return firstCompleter.future;
          });

          final secondFuture = mutation.run(() {
            started.add(2);
            return secondCompleter.future;
          });

          expect(started, [1]);
          expect(mutation.mounted, isTrue);

          firstCompleter.complete(1);

          expect(await firstFuture, isA<MutationSucceeded<int>>());
          expect(started, [1, 2]);
          expect(mutation.mounted, isTrue);

          secondCompleter.complete(2);

          expect(await secondFuture, isA<MutationSucceeded<int>>());

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isFalse);
        },
      );
    });

    group('concurrency and disposal', () {
      test(
        'loading mutation remains alive while another execution is active',
        () async {
          final group = MutationGroup<int>();
          final mutation = group('key');

          final first = Completer<int>();
          final second = Completer<int>();

          final firstFuture = mutation.run(() => first.future);
          final secondFuture = mutation.run(() => second.future);

          await Future<void>.delayed(Duration.zero);

          expect(mutation.mounted, isTrue);
          expect(mutation.isLoading, isTrue);

          second.complete(2);

          final secondResult = await secondFuture;

          expect(secondResult, isA<MutationSucceeded<int>>());
          expect((secondResult as MutationSucceeded<int>).data, 2);

          await Future<void>.delayed(Duration.zero);

          // The first execution is still active, so the group must retain
          // the mutation even though the second execution has completed.
          expect(mutation.mounted, isTrue);

          first.complete(1);

          final firstResult = await firstFuture;

          expect(firstResult, isA<MutationSucceeded<int>>());
          expect((firstResult as MutationSucceeded<int>).data, 1);

          group.dispose();
        },
      );
      test(
        'stale concurrent group execution cannot overwrite latest state',
        () async {
          final group = MutationGroup<int>(
            concurrency: MutationConcurrency.latestOnly,
          );
          final mutation = group('key');
          addTearDown(group.dispose);

          final first = Completer<int>();
          final second = Completer<int>();

          final firstFuture = mutation.run(() => first.future);
          final secondFuture = mutation.run(() => second.future);

          second.complete(2);

          final secondResult = await secondFuture;

          expect(secondResult, isA<MutationSucceeded<int>>());
          expect(mutation.isSuccess, isTrue);
          expect(mutation.data, 2);

          first.complete(1);

          final firstResult = await firstFuture;

          expect(firstResult, isA<MutationIgnored<int>>());
          expect(
            (firstResult as MutationIgnored<int>).reason,
            MutationIgnoreReason.replaced,
          );

          expect(mutation.isSuccess, isTrue);
          expect(mutation.data, 2);
        },
      );
      test(
        'disposing group while execution is active does not prevent executor completion',
        () async {
          final group = MutationGroup<int>();
          final completer = Completer<int>();

          final mutation = group('key');
          final future = mutation.run(() => completer.future);

          expect(mutation.isLoading, isTrue);

          group.dispose();

          expect(mutation.mounted, isFalse);

          // The underlying action can still complete after disposal.
          completer.complete(100);

          final result = await future;

          expect(result, isA<MutationIgnored<int>>());
          expect(
            (result as MutationIgnored<int>).reason,
            MutationIgnoreReason.disposed,
          );

          expect(mutation.mounted, isFalse);
        },
      );
    });
    group('NotifierObserver', () {
      setUp(() {
        ChangeNotifierKit.resetForTesting();
      });
      test('observes mutation lifecycle events on success', () async {
        final observer = _TestNotifierObserver();
        ChangeNotifierKit.configure(observer: observer);

        final mutation = Mutation<int>();

        expect(observer.created, contains(mutation));

        await mutation.run(() async => 42);

        expect(observer.changes, hasLength(2));

        expect(observer.changes[0].currentState, isA<MutationIdle<int>>());
        expect(observer.changes[0].nextState, isA<MutationLoading<int>>());

        expect(observer.changes[1].currentState, isA<MutationLoading<int>>());
        expect(observer.changes[1].nextState, isA<MutationSuccess<int>>());

        expect(observer.errors, isEmpty);

        mutation.dispose();

        expect(observer.disposed, contains(mutation));
      });

      test('observes mutation lifecycle events on error', () async {
        final observer = _TestNotifierObserver();
        ChangeNotifierKit.configure(observer: observer);

        final mutation = Mutation<int>();
        final exception = StateError('failure');

        try {
          await mutation.run(() async {
            throw exception;
          });
        } catch (error) {
          expect(error, same(exception));
        }

        expect(observer.changes, hasLength(2));

        expect(observer.changes[0].currentState, isA<MutationIdle<int>>());
        expect(observer.changes[0].nextState, isA<MutationLoading<int>>());

        expect(observer.changes[1].currentState, isA<MutationLoading<int>>());
        expect(observer.changes[1].nextState, isA<MutationError<int>>());

        expect(observer.errors, hasLength(1));
        expect(observer.errors.single, same(exception));

        mutation.dispose();

        expect(observer.disposed, contains(mutation));
      });
      test(
        'reports observer onChange exceptions without failing mutation execution',
        () async {
          final observer = _TestNotifierObserver()..throwOnChange = true;

          final reportedErrors = <FlutterErrorDetails>[];
          final previousHandler = FlutterError.onError;

          FlutterError.onError = reportedErrors.add;
          addTearDown(() {
            FlutterError.onError = previousHandler;
          });

          ChangeNotifierKit.configure(observer: observer);

          final mutation = Mutation<int>();
          addTearDown(mutation.dispose);

          final result = await mutation.run(() async => 42);

          expect(result, isA<MutationSucceeded<int>>());
          expect((result as MutationSucceeded<int>).data, 42);

          expect(mutation.isSuccess, isTrue);
          expect(mutation.data, 42);

          // Observer failures aren't mutation execution errors.
          expect(observer.errors, isEmpty);

          // Both Loading and Success transitions invoke the observer.
          expect(reportedErrors, hasLength(2));
          expect(
            reportedErrors.every(
              (details) =>
                  details.exception is StateError &&
                  details.exception.toString().contains(
                    'observer onChange failed',
                  ),
            ),
            isTrue,
          );
        },
      );
    });
  });
}

class _TestNotifierObserver extends NotifierObserver {
  final created = <NotifierBase>[];
  final changes = <Change<dynamic>>[];
  final errors = <Object>[];
  final disposed = <NotifierBase>[];
  bool throwOnChange = false;

  @override
  void onCreate(NotifierBase notifier) {
    super.onCreate(notifier);
    created.add(notifier);
  }

  @override
  void onChange(NotifierBase notifier, Change<dynamic> change) {
    super.onChange(notifier, change);
    if (throwOnChange) {
      throw StateError('observer onChange failed');
    }
    changes.add(change);
  }

  @override
  void onError(NotifierBase notifier, Object error, StackTrace stackTrace) {
    super.onError(notifier, error, stackTrace);
    errors.add(error);
  }

  @override
  void onDispose(NotifierBase notifier) {
    super.onDispose(notifier);
    disposed.add(notifier);
  }
}
