import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/test_error.dart';

void main() {
  tearDown(resetMutationsForTesting);

  group('Mutation', () {
    group('construction', () {
      test('starts idle', () {
        final Mutation<int> mutation = createMutation<int>();

        expect(mutation.state, isA<MutationIdle<int>>());
        expect(mutation.isIdle, isTrue);
        expect(mutation.isLoading, isFalse);
        expect(mutation.isSuccess, isFalse);
        expect(mutation.isError, isFalse);
        expect(mutation.dataOrNull, isNull);
        expect(mutation.isDisposed, isFalse);
      });

      test('is a StateSource of its MutationState', () {
        final Mutation<int> mutation = createMutation<int>();

        expect(mutation, isA<StateSource<MutationState<int>>>());
      });

      test('runs overlapping executions in parallel by default', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        int started = 0;

        final Future<MutationResult<int>> firstRun = mutation.run(() {
          started++;
          return first.future;
        });
        final Future<MutationResult<int>> secondRun = mutation.run(() {
          started++;
          return second.future;
        });

        expect(started, 2);

        first.complete(1);
        second.complete(2);

        expect(await firstRun, isA<MutationSucceeded<int>>());
        expect(await secondRun, isA<MutationSucceeded<int>>());
      });

      test('uses the configured default concurrency', () async {
        configureMutations(concurrency: MutationConcurrency.ignoreIfBusy);
        final Mutation<int> mutation = createMutation<int>();
        final Completer<int> active = Completer<int>();

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );

        expectIgnored(
          await mutation.run(() async => 2),
          MutationIgnoreReason.busy,
        );

        active.complete(1);
        expect(await activeRun, isA<MutationSucceeded<int>>());
      });

      test('prefers its own concurrency over the configured one', () async {
        configureMutations(concurrency: MutationConcurrency.ignoreIfBusy);
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Completer<int> active = Completer<int>();
        bool queuedStarted = false;

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );
        final Future<MutationResult<int>> queuedRun = mutation.run(() async {
          queuedStarted = true;
          return 2;
        });

        expect(queuedStarted, isFalse);

        active.complete(1);
        await activeRun;

        expect(await queuedRun, isA<MutationSucceeded<int>>());
        expect(queuedStarted, isTrue);
      });
    });

    group('run', () {
      test('enters loading before calling the action', () async {
        final Mutation<int> mutation = createMutation<int>();
        final List<MutationState<int>> states = recordStates(mutation);
        MutationState<int>? stateInAction;

        final Future<MutationResult<int>> run = mutation.run(() async {
          stateInAction = mutation.state;
          return 1;
        });

        expect(stateInAction, isA<MutationLoading<int>>());
        expect(mutation.isLoading, isTrue);
        expect(states, <Matcher>[isA<MutationLoading<int>>()]);

        await run;
      });

      test('publishes MutationSuccess and returns MutationSucceeded', () async {
        final Mutation<int> mutation = createMutation<int>();
        final List<MutationState<int>> states = recordStates(mutation);

        final MutationResult<int> result = await mutation.run(() async => 42);

        expect(
          result,
          isA<MutationSucceeded<int>>().having(
            (MutationSucceeded<int> succeeded) => succeeded.data,
            'data',
            42,
          ),
        );
        expect(states, <Matcher>[
          isA<MutationLoading<int>>(),
          isA<MutationSuccess<int>>(),
        ]);
        expect(mutation.isSuccess, isTrue);
        expect(mutation.data, 42);
        expect(mutation.dataOrNull, 42);
      });

      test('publishes MutationError and returns MutationErrored', () async {
        final Mutation<int> mutation = createMutation<int>();
        const TestError error = TestError('Request failed.');

        final MutationResult<int> result = await mutation.run(
          () async => throw error,
        );

        final MutationError<int> state = mutation.state as MutationError<int>;
        final MutationErrored<int> errored = result as MutationErrored<int>;

        expect(state.error, same(error));
        expect(state.errorInfo, ErrorInfo(message: error.toString()));
        expect(state.message, error.toString());
        expect(errored.error, same(error));
        expect(errored.stackTrace, same(state.stackTrace));
        expect(mutation.isError, isTrue);
        expect(mutation.dataOrNull, isNull);
      });

      test('returns errors thrown synchronously by the action', () async {
        final Mutation<int> mutation = createMutation<int>();
        const TestError error = TestError('Invalid argument.');

        final MutationResult<int> result = await mutation.run(
          () => throw error,
        );

        expect((result as MutationErrored<int>).error, same(error));
        expect((mutation.state as MutationError<int>).error, same(error));
      });

      test('supports nullable and void results', () async {
        final Mutation<int?> nullable = createMutation<int?>();
        final Mutation<void> voidMutation = createMutation<void>();

        expect(
          await nullable.run(() async => null),
          isA<MutationSucceeded<int?>>(),
        );
        expect(nullable.isSuccess, isTrue);
        expect(nullable.data, isNull);

        expect(
          await voidMutation.run(() async {}),
          isA<MutationSucceeded<void>>(),
        );
        expect(voidMutation.isSuccess, isTrue);
      });

      test('can run again after a success or an error', () async {
        final Mutation<int> mutation = createMutation<int>();

        await mutation.run(() async => 1);
        await mutation.run(() async => throw const TestError('Failed.'));
        expect(mutation.isError, isTrue);

        expect(
          await mutation.run(() async => 2),
          isA<MutationSucceeded<int>>(),
        );
        expect(mutation.data, 2);
      });

      test('throws a StateError when reading data outside a success', () {
        final Mutation<int> mutation = createMutation<int>();

        expect(
          () => mutation.data,
          throwsA(
            isA<StateError>().having(
              (StateError error) => error.message,
              'message',
              'Data is only available when the current state is a '
                  'MutationSuccess. Current state: MutationIdle<int>.',
            ),
          ),
        );
      });
    });

    group('callbacks', () {
      test('calls onSuccess with the data after publishing success', () async {
        final Mutation<int> mutation = createMutation<int>();
        int? received;
        MutationState<int>? stateInCallback;

        await mutation.run(
          () async => 7,
          onSuccess: (int data) {
            received = data;
            stateInCallback = mutation.state;
          },
        );

        expect(received, 7);
        expect(stateInCallback, isA<MutationSuccess<int>>());
      });

      test('calls onError with the error after publishing it', () async {
        final Mutation<int> mutation = createMutation<int>();
        const TestError error = TestError('Failed.');
        Object? received;
        StackTrace? receivedStackTrace;
        MutationState<int>? stateInCallback;

        await mutation.run(
          () async => throw error,
          onError: (Object error, StackTrace stackTrace) {
            received = error;
            receivedStackTrace = stackTrace;
            stateInCallback = mutation.state;
          },
        );

        expect(received, same(error));
        expect(
          receivedStackTrace,
          same((mutation.state as MutationError<int>).stackTrace),
        );
        expect(stateInCallback, isA<MutationError<int>>());
      });

      test('awaits an asynchronous onSuccess', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> callback = Completer<void>();
        bool isCompleted = false;

        final Future<MutationResult<int>> run = mutation.run(
          () async => 7,
          onSuccess: (_) => callback.future,
        );
        unawaited(run.then((_) => isCompleted = true));

        await flushMicrotasks();
        expect(mutation.isSuccess, isTrue);
        expect(isCompleted, isFalse);

        callback.complete();
        expect(await run, isA<MutationSucceeded<int>>());
      });

      test('awaits an asynchronous onError', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> callback = Completer<void>();
        bool isCompleted = false;

        final Future<MutationResult<int>> run = mutation.run(
          () async => throw const TestError('Failed.'),
          onError: (_, _) => callback.future,
        );
        unawaited(run.then((_) => isCompleted = true));

        await flushMicrotasks();
        expect(mutation.isError, isTrue);
        expect(isCompleted, isFalse);

        callback.complete();
        expect(await run, isA<MutationErrored<int>>());
      });

      test('completes with the error of a throwing onSuccess', () async {
        final Mutation<int> mutation = createMutation<int>();
        const TestError callbackError = TestError('Callback failed.');

        await expectLater(
          mutation.run(() async => 10, onSuccess: (_) => throw callbackError),
          throwsA(same(callbackError)),
        );
        expect(mutation.data, 10);
      });

      test('completes with the error of a throwing onError', () async {
        final Mutation<int> mutation = createMutation<int>();
        const TestError actionError = TestError('Action failed.');
        const TestError callbackError = TestError('Callback failed.');

        await expectLater(
          mutation.run(
            () async => throw actionError,
            onError: (_, _) => throw callbackError,
          ),
          throwsA(same(callbackError)),
        );
        expect((mutation.state as MutationError<int>).error, same(actionError));
      });
    });

    group('error information', () {
      test('maps the error once for the state and the result', () async {
        int calls = 0;
        configureMutations(
          errorInfoMapper: (_, _) {
            calls++;
            return const ErrorInfo(message: 'Unable to save.', code: 'save');
          },
        );
        final Mutation<int> mutation = createMutation<int>();

        final MutationResult<int> result = await mutation.run(
          () async => throw const TestError('Database failure.'),
        );

        final MutationError<int> state = mutation.state as MutationError<int>;

        expect(calls, 1);
        expect(
          state.errorInfo,
          const ErrorInfo(message: 'Unable to save.', code: 'save'),
        );
        expect(state.message, 'Unable to save.');
        expect(
          (result as MutationErrored<int>).errorInfo,
          same(state.errorInfo),
        );
      });

      test('passes the original error and stack trace to the mapper', () async {
        const TestError error = TestError('Failed.');
        final StackTrace stackTrace = StackTrace.current;
        Object? receivedError;
        StackTrace? receivedStackTrace;
        configureMutations(
          errorInfoMapper: (Object error, StackTrace stackTrace) {
            receivedError = error;
            receivedStackTrace = stackTrace;
            return const ErrorInfo(message: 'Mapped.');
          },
        );
        final Mutation<int> mutation = createMutation<int>();

        await mutation.run(() => Future<int>.error(error, stackTrace));

        expect(receivedError, same(error));
        expect(receivedStackTrace, same(stackTrace));
      });

      test('falls back to the error string when the mapper throws', () async {
        final List<Object> reported = <Object>[];
        const TestError mapperError = TestError('Mapper failed.');
        const TestError error = TestError('Operation failed.');
        configureMutations(errorInfoMapper: (_, _) => throw mapperError);
        final Mutation<int> mutation = createMutation<int>();
        Object? callbackError;

        final MutationResult<int>? result =
            await runZonedGuarded<Future<MutationResult<int>>>(
              () => mutation.run(
                () async => throw error,
                onError: (Object error, _) => callbackError = error,
              ),
              (Object error, _) => reported.add(error),
            );

        final MutationError<int> state = mutation.state as MutationError<int>;

        expect(reported, <Object>[mapperError]);
        expect(state.errorInfo, ErrorInfo(message: error.toString()));
        expect(
          (result! as MutationErrored<int>).errorInfo,
          same(state.errorInfo),
        );
        expect(callbackError, same(error));
      });
    });

    group('reset', () {
      test('returns a success or an error to idle', () async {
        final Mutation<int> mutation = createMutation<int>();

        await mutation.run(() async => 42);
        mutation.reset();

        expect(mutation.state, isA<MutationIdle<int>>());
        expect(mutation.dataOrNull, isNull);

        await mutation.run(() async => throw const TestError('Failed.'));
        mutation.reset();

        expect(mutation.isIdle, isTrue);
      });

      test('publishes idle only when the state changes', () async {
        final Mutation<int> mutation = createMutation<int>();
        final List<MutationState<int>> states = recordStates(mutation);

        mutation.reset();
        expect(states, isEmpty);

        await mutation.run(() async => 42);
        mutation.reset();

        expect(states, hasLength(3));
        expect(states.last, isA<MutationIdle<int>>());
      });

      test('ignores an active execution that later succeeds', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<int> action = Completer<int>();
        int successCalls = 0;

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
          onSuccess: (_) => successCalls++,
        );

        mutation.reset();
        action.complete(42);

        expectIgnored(await run, MutationIgnoreReason.reset);
        expect(successCalls, 0);
        expect(mutation.isIdle, isTrue);
      });

      test('ignores an active execution that later fails', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<int> action = Completer<int>();
        int errorCalls = 0;

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
          onError: (_, _) => errorCalls++,
        );

        mutation.reset();
        action.completeError(const TestError('Outdated failure.'));

        expectIgnored(await run, MutationIgnoreReason.reset);
        expect(errorCalls, 0);
        expect(mutation.isIdle, isTrue);
      });

      test('ignores queued executions without starting them', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Completer<int> active = Completer<int>();
        bool queuedStarted = false;

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );
        final Future<MutationResult<int>> queuedRun = mutation.run(() async {
          queuedStarted = true;
          return 2;
        });

        mutation.reset();

        expectIgnored(await queuedRun, MutationIgnoreReason.reset);
        expect(queuedStarted, isFalse);

        active.complete(1);
        expectIgnored(await activeRun, MutationIgnoreReason.reset);
        expect(mutation.isIdle, isTrue);
      });

      test('ignores an execution reset by a subscriber on loading', () async {
        final Mutation<int> mutation = createMutation<int>();
        bool isActionCalled = false;
        final StateSubscription subscription = mutation.subscribe((
          MutationState<int> state,
        ) {
          if (state.isLoading) mutation.reset();
        });
        addTearDown(subscription.cancel);

        final MutationResult<int> result = await mutation.run(() async {
          isActionCalled = true;
          return 1;
        });

        expectIgnored(result, MutationIgnoreReason.reset);
        expect(isActionCalled, isFalse);
        expect(mutation.isIdle, isTrue);
      });

      test('keeps an execution started after the reset', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        Future<MutationResult<int>>? secondRun;
        final StateSubscription subscription = mutation.subscribe((
          MutationState<int> state,
        ) {
          if (state.isIdle) secondRun ??= mutation.run(() => second.future);
        });
        addTearDown(subscription.cancel);

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        mutation.reset();

        expect(secondRun, isNotNull);
        expect(mutation.isLoading, isTrue);

        second.complete(2);
        expect(await secondRun!, isA<MutationSucceeded<int>>());

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.reset);
        expect(mutation.data, 2);
      });

      for (final MutationConcurrency concurrency
          in MutationConcurrency.values) {
        test('lets a new execution start right away under '
            '${concurrency.name}', () async {
          final Mutation<int> mutation = createMutation<int>(
            concurrency: concurrency,
          );
          final Completer<int> first = Completer<int>();
          final Completer<int> second = Completer<int>();
          final List<int> successes = <int>[];

          final Future<MutationResult<int>> firstRun = mutation.run(
            () => first.future,
            onSuccess: successes.add,
          );
          mutation.reset();
          final Future<MutationResult<int>> secondRun = mutation.run(
            () => second.future,
            onSuccess: successes.add,
          );

          expect(mutation.isLoading, isTrue);

          // The first operation still runs, and ends before the second one.
          first.complete(1);
          expectIgnored(await firstRun, MutationIgnoreReason.reset);
          expect(mutation.isLoading, isTrue);

          second.complete(2);
          expect(await secondRun, isA<MutationSucceeded<int>>());
          expect(mutation.data, 2);
          expect(successes, <int>[2]);
        });
      }

      test('a new execution keeps the mutation busy after the old one '
          'ends', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.ignoreIfBusy,
        );
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        mutation.reset();
        final Future<MutationResult<int>> secondRun = mutation.run(
          () => second.future,
        );

        expectIgnored(
          await mutation.run(() async => 3),
          MutationIgnoreReason.busy,
        );

        first.complete(1);
        await firstRun;
        expectIgnored(
          await mutation.run(() async => 4),
          MutationIgnoreReason.busy,
        );

        second.complete(2);
        await secondRun;
        expect(
          await mutation.run(() async => 5),
          isA<MutationSucceeded<int>>(),
        );
      });

      test('an old execution that ends does not start the queue of the new '
          'ones', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();
        final List<int> started = <int>[];

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        mutation.reset();
        final Future<MutationResult<int>> secondRun = mutation.run(() {
          started.add(2);
          return second.future;
        });
        final Future<MutationResult<int>> thirdRun = mutation.run(() async {
          started.add(3);
          return 3;
        });

        first.complete(1);
        await firstRun;
        expect(started, <int>[2]);

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(await thirdRun, isA<MutationSucceeded<int>>());
        expect(started, <int>[2, 3]);
      });

      test('works again after several resets in a row', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.ignoreIfBusy,
        );
        final List<Completer<int>> actions = <Completer<int>>[];
        final List<Future<MutationResult<int>>> runs =
            <Future<MutationResult<int>>>[];

        for (int index = 0; index < 3; index++) {
          final Completer<int> action = Completer<int>();
          actions.add(action);
          runs.add(mutation.run(() => action.future));
          mutation.reset();
        }

        expect(
          await mutation.run(() async => 42),
          isA<MutationSucceeded<int>>(),
        );

        for (final Completer<int> action in actions) {
          action.complete(0);
        }
        for (final MutationResult<int> result in await Future.wait(runs)) {
          expectIgnored(result, MutationIgnoreReason.reset);
        }
        expect(mutation.data, 42);
      });

      for (final MutationConcurrency concurrency in <MutationConcurrency>[
        MutationConcurrency.ignoreIfBusy,
        MutationConcurrency.queue,
      ]) {
        test('does not wait for the callback of a committed execution under '
            '${concurrency.name}', () async {
          final Mutation<int> mutation = createMutation<int>(
            concurrency: concurrency,
          );
          final Completer<void> callback = Completer<void>();

          final Future<MutationResult<int>> firstRun = mutation.run(
            () async => 1,
            onSuccess: (_) => callback.future,
          );
          await flushMicrotasks();
          mutation.reset();

          expect(
            await mutation.run(() async => 2),
            isA<MutationSucceeded<int>>(),
          );

          callback.complete();
          expect(await firstRun, isA<MutationSucceeded<int>>());
          expect(mutation.data, 2);
        });
      }

      test('does not ignore an outcome that was committed', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> callback = Completer<void>();

        final Future<MutationResult<int>> run = mutation.run(
          () async => 5,
          onSuccess: (_) => callback.future,
        );

        await flushMicrotasks();
        mutation.reset();
        callback.complete();

        expect(await run, isA<MutationSucceeded<int>>());
        expect(mutation.isIdle, isTrue);
      });
    });

    group('dispose', () {
      test('marks the mutation disposed and can be called twice', () {
        final Mutation<int> mutation = Mutation<int>();

        mutation
          ..dispose()
          ..dispose();

        expect(mutation.isDisposed, isTrue);
      });

      test('asserts when the mutation is used afterwards', () async {
        final Mutation<int> mutation = Mutation<int>()..dispose();

        await expectLater(
          mutation.run(() async => 1),
          throwsA(isA<AssertionError>()),
        );
        expect(mutation.reset, throwsA(isA<AssertionError>()));
        expect(
          () => mutation.subscribe((_) {}),
          throwsA(isA<AssertionError>()),
        );
      });

      test('ignores an active execution without calling back', () async {
        final Mutation<int> mutation = Mutation<int>();
        final Completer<int> action = Completer<int>();
        int successCalls = 0;

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
          onSuccess: (_) => successCalls++,
        );

        mutation.dispose();
        action.complete(42);

        expectIgnored(await run, MutationIgnoreReason.disposed);
        expect(successCalls, 0);
        expect(mutation.state, isA<MutationLoading<int>>());
      });

      test('ignores queued executions without starting them', () async {
        final Mutation<int> mutation = Mutation<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Completer<int> active = Completer<int>();
        bool queuedStarted = false;

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );
        final Future<MutationResult<int>> queuedRun = mutation.run(() async {
          queuedStarted = true;
          return 2;
        });

        mutation.dispose();

        expectIgnored(await queuedRun, MutationIgnoreReason.disposed);
        expect(queuedStarted, isFalse);

        active.complete(1);
        expectIgnored(await activeRun, MutationIgnoreReason.disposed);
      });

      test('stops delivering states to subscribers', () async {
        final Mutation<int> mutation = Mutation<int>();
        final Completer<int> action = Completer<int>();
        final List<MutationState<int>> states = <MutationState<int>>[];
        mutation.subscribe(states.add);

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        mutation.dispose();
        action.complete(1);
        await run;

        expect(states, <Matcher>[isA<MutationLoading<int>>()]);
      });

      test('lets a committed callback finish', () async {
        final Mutation<int> mutation = Mutation<int>();
        final Completer<void> callback = Completer<void>();

        final Future<MutationResult<int>> run = mutation.run(
          () async => 9,
          onSuccess: (_) => callback.future,
        );

        await flushMicrotasks();
        mutation.dispose();
        callback.complete();

        expect(await run, isA<MutationSucceeded<int>>());
      });

      test(
        'does not start an execution disposed by a subscriber on loading',
        () async {
          final Mutation<int> mutation = Mutation<int>();
          bool isActionCalled = false;
          mutation.subscribe((MutationState<int> state) {
            if (state.isLoading) mutation.dispose();
          });

          final MutationResult<int> result = await mutation.run(() async {
            isActionCalled = true;
            return 1;
          });

          expectIgnored(result, MutationIgnoreReason.disposed);
          expect(isActionCalled, isFalse);
          expect(mutation.isDisposed, isTrue);
        },
      );

      test('can be called while subscribers are being notified', () async {
        final Mutation<int> mutation = Mutation<int>();
        final List<MutationState<int>> later = <MutationState<int>>[];
        mutation.subscribe((MutationState<int> state) {
          if (state.isSuccess) mutation.dispose();
        });
        mutation.subscribe(later.add);

        final MutationResult<int> result = await mutation.run(() async => 1);

        expect(result, isA<MutationSucceeded<int>>());
        expect(mutation.isDisposed, isTrue);
        // The second subscriber isn't called after the disposal.
        expect(later, <Matcher>[isA<MutationLoading<int>>()]);
      });

      test(
        'skips callbacks when a subscriber disposes it on the outcome',
        () async {
          final Mutation<int> mutation = Mutation<int>();
          int successCalls = 0;
          int errorCalls = 0;
          mutation.subscribe((MutationState<int> state) {
            if (!state.isLoading) mutation.dispose();
          });

          final MutationResult<int> result = await mutation.run(
            () async => 1,
            onSuccess: (_) => successCalls++,
          );

          expect(result, isA<MutationSucceeded<int>>());
          expect(successCalls, 0);

          final Mutation<int> failing = Mutation<int>();
          failing.subscribe((MutationState<int> state) {
            if (!state.isLoading) failing.dispose();
          });

          final MutationResult<int> failed = await failing.run(
            () async => throw const TestError('Failed.'),
            onError: (_, _) => errorCalls++,
          );

          expect(failed, isA<MutationErrored<int>>());
          expect(errorCalls, 0);
        },
      );
    });
  });
}
