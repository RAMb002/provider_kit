import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/test_error.dart';

void main() {
  group('MutationConcurrency', () {
    group('parallel', () {
      test('lets every execution publish its outcome', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.parallel,
        );
        final List<MutationState<int>> states = recordStates(mutation);
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        final List<int> successes = <int>[];

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
          onSuccess: successes.add,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () => second.future,
          onSuccess: successes.add,
        );

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(mutation.data, 2);

        first.complete(1);
        expect(await firstRun, isA<MutationSucceeded<int>>());

        // The execution that completes last owns the state.
        expect(mutation.data, 1);
        expect(successes, <int>[2, 1]);
        expect(states, <Matcher>[
          isA<MutationLoading<int>>(),
          isA<MutationSuccess<int>>(),
          isA<MutationSuccess<int>>(),
        ]);
      });
    });

    group('latestOnly', () {
      test('ignores a replaced execution and its callbacks', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        int firstCallbacks = 0;

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
          onSuccess: (_) => firstCallbacks++,
          onError: (_, _) => firstCallbacks++,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () => second.future,
        );

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
        expect(firstCallbacks, 0);
        expect(mutation.data, 2);
      });

      test('ignores a replaced execution that fails later', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        int errorCalls = 0;

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
          onError: (_, _) => errorCalls++,
        );
        await mutation.run(() async => 2);

        first.completeError(const TestError('Outdated failure.'));

        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
        expect(errorCalls, 0);
        expect(mutation.data, 2);
      });

      test('ignores a replaced execution that completes first', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () => second.future,
        );

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
        expect(mutation.isLoading, isTrue);

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(mutation.data, 2);
      });

      test('does not notify when a replaced execution completes', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final List<MutationState<int>> states = recordStates(mutation);
        final Completer<int> first = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        await mutation.run(() async => 2);

        expect(states, hasLength(2));

        first.complete(1);
        await firstRun;

        expect(states, hasLength(2));
      });

      test(
        'does not replace an execution whose outcome is committed',
        () async {
          final Mutation<int> mutation = createMutation<int>(
            concurrency: MutationConcurrency.latestOnly,
          );
          final Completer<void> callback = Completer<void>();

          final Future<MutationResult<int>> firstRun = mutation.run(
            () async => 1,
            onSuccess: (_) => callback.future,
          );
          await flushMicrotasks();

          final Future<MutationResult<int>> secondRun = mutation.run(
            () async => 2,
          );
          callback.complete();

          expect(await firstRun, isA<MutationSucceeded<int>>());
          expect(await secondRun, isA<MutationSucceeded<int>>());
          expect(mutation.data, 2);
        },
      );
    });

    group('ignoreIfBusy', () {
      test('ignores an execution without starting it while busy', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.ignoreIfBusy,
        );
        final Completer<int> active = Completer<int>();
        bool secondStarted = false;
        int secondCallbacks = 0;

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );
        final MutationResult<int> secondResult = await mutation.run(() async {
          secondStarted = true;
          return 2;
        }, onSuccess: (_) => secondCallbacks++);

        expectIgnored(secondResult, MutationIgnoreReason.busy);
        expect(secondStarted, isFalse);
        expect(secondCallbacks, 0);
        expect(mutation.isLoading, isTrue);

        active.complete(1);
        expect(await activeRun, isA<MutationSucceeded<int>>());
        expect(mutation.data, 1);
      });

      test('stays busy until the callbacks of the execution finish', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.ignoreIfBusy,
        );
        final Completer<void> callback = Completer<void>();

        final Future<MutationResult<int>> activeRun = mutation.run(
          () async => 1,
          onSuccess: (_) => callback.future,
        );
        await flushMicrotasks();

        expectIgnored(
          await mutation.run(() async => 2),
          MutationIgnoreReason.busy,
        );

        callback.complete();
        await activeRun;

        expect(
          await mutation.run(() async => 3),
          isA<MutationSucceeded<int>>(),
        );
        expect(mutation.data, 3);
      });
    });

    group('queue', () {
      test('runs executions in order and continues after a failure', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        final Completer<int> third = Completer<int>();
        final List<int> started = <int>[];

        final Future<MutationResult<int>> firstRun = mutation.run(() {
          started.add(1);
          return first.future;
        });
        final Future<MutationResult<int>> secondRun = mutation.run(() {
          started.add(2);
          return second.future;
        });
        final Future<MutationResult<int>> thirdRun = mutation.run(() {
          started.add(3);
          return third.future;
        });

        expect(started, <int>[1]);

        first.completeError(const TestError('First failed.'));
        expect(await firstRun, isA<MutationErrored<int>>());
        expect(started, <int>[1, 2]);

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(started, <int>[1, 2, 3]);

        third.complete(3);
        expect(await thirdRun, isA<MutationSucceeded<int>>());
        expect(mutation.data, 3);
      });

      test('continues after a callback throws', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        const TestError callbackError = TestError('Callback failed.');

        final Future<MutationResult<int>> firstRun = mutation.run(
          () async => 1,
          onSuccess: (_) => throw callbackError,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () async => 2,
        );

        await expectLater(firstRun, throwsA(same(callbackError)));
        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(mutation.data, 2);
      });

      test('publishes loading again for each queued execution', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final List<MutationState<int>> states = recordStates(mutation);

        final Future<MutationResult<int>> firstRun = mutation.run(
          () async => 1,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () async => 2,
        );
        await Future.wait(<Future<MutationResult<int>>>[firstRun, secondRun]);

        expect(states, <Matcher>[
          isA<MutationLoading<int>>(),
          isA<MutationSuccess<int>>(),
          isA<MutationLoading<int>>(),
          isA<MutationSuccess<int>>(),
        ]);
      });
    });

    test('applies to each mutation independently', () async {
      final Mutation<int> first = createMutation<int>(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );
      final Mutation<int> second = createMutation<int>(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );
      final Completer<int> active = Completer<int>();

      final Future<MutationResult<int>> firstRun = first.run(
        () => active.future,
      );

      expect(await second.run(() async => 2), isA<MutationSucceeded<int>>());

      active.complete(1);
      expect(await firstRun, isA<MutationSucceeded<int>>());
    });
  });
}
