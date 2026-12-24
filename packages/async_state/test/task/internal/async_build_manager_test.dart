import 'dart:async';

import 'package:async_state/src/task/internal/async_build_manager.dart';
import 'package:test/test.dart';

const Duration _testTimeout = Duration(seconds: 3);

Future<T> _within<T>(Future<T> future) {
  return future.timeout(_testTimeout);
}

Future<void> _withinAll(Iterable<Future<void>> futures) {
  return _within(Future.wait<void>(futures));
}

/// Controls when each operation starts and finishes.
///
/// Every executor invocation waits on its own gate, allowing tests to
/// deterministically simulate concurrent and superseded operations.
final class _ControlledExecutor {
  _ControlledExecutor(int operationCount)
    : gates = List.generate(operationCount, (_) => Completer<void>()),
      started = List.generate(operationCount, (_) => Completer<int>()),
      finished = List.generate(operationCount, (_) => Completer<void>());

  final List<Completer<void>> gates;
  final List<Completer<int>> started;
  final List<Completer<void>> finished;

  final List<int> tokens = [];
  final List<AsyncBuildReason> reasons = [];

  int calls = 0;

  Iterable<Future<void>> get finishedFutures =>
      finished.map((Completer<void> completer) => completer.future);

  Future<void> call(int token, AsyncBuildReason reason) async {
    final int index = calls++;

    if (index >= gates.length) {
      throw StateError('Unexpected build execution: ${index + 1}.');
    }

    tokens.add(token);
    reasons.add(reason);
    started[index].complete(token);

    try {
      await gates[index].future;
    } finally {
      finished[index].complete();
    }
  }

  void release(int index) {
    if (!gates[index].isCompleted) {
      gates[index].complete();
    }
  }

  void fail(int index, Object error, StackTrace stackTrace) {
    assert(
      index >= 0 && index < calls,
      'Cannot fail an operation that has not started.',
    );
    if (!gates[index].isCompleted) {
      gates[index].completeError(error, stackTrace);
    }
  }

  void releaseAll() {
    for (final Completer<void> gate in gates) {
      if (!gate.isCompleted) {
        gate.complete();
      }
    }
  }
}

final class _CapturedFailure {
  const _CapturedFailure(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

/// Attaches an error handler immediately, avoiding unhandled-error races.
Future<_CapturedFailure> _captureFailure(Future<void> operation) async {
  try {
    await _within(operation);
  } catch (error, stackTrace) {
    return _CapturedFailure(error, stackTrace);
  }

  throw StateError('Expected the operation to fail.');
}

void _registerCleanup(AsyncBuildManager manager, _ControlledExecutor executor) {
  addTearDown(() async {
    manager.dispose();
    executor.releaseAll();

    // Wait only for operations that actually started. Pending operations that
    // never started intentionally have no executor completion to wait for.
    final List<Future<void>> startedOperations = [
      for (int i = 0; i < executor.calls; i++) executor.finished[i].future,
    ];

    if (startedOperations.isNotEmpty) {
      await _withinAll(startedOperations);
    }
  });
}

void main() {
  group('AsyncBuildManager', () {
    group('startInitial', () {
      test(
        'starts initial work once and joins an active initial operation',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          final _ControlledExecutor executor = _ControlledExecutor(1);

          _registerCleanup(manager, executor);

          final Future<void> first = manager.startInitial(executor.call);
          final int token = await _within(executor.started[0].future);

          final Future<void> second = manager.startInitial(executor.call);

          expect(executor.calls, 1);
          expect(executor.reasons, [AsyncBuildReason.initial]);
          expect(manager.isCurrent(token), isTrue);

          executor.release(0);

          await _withinAll([first, second]);

          expect(executor.calls, 1);
          expect(executor.finished[0].isCompleted, isTrue);
        },
      );

      test('coalesces pending rebuilds and joins the same operation from '
          'initial and refresh requests', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        int invalidations = 0;
        manager.bindOperationInvalidator(() => invalidations++);

        final Future<void> first = manager.rebuild(executor.call);
        final Future<void> second = manager.rebuild(executor.call);
        final Future<void> third = manager.rebuild(executor.call);

        // Rebuild execution is deferred to a microtask.
        expect(executor.calls, 0);

        final Future<void> initial = manager.startInitial(executor.call);
        final Future<void> refresh = manager.refresh(executor.call);

        final int token = await _within(executor.started[0].future);

        expect(executor.calls, 1);
        expect(executor.reasons, [AsyncBuildReason.rebuild]);

        // The pending operation must use the newest generation.
        expect(manager.isCurrent(token), isTrue);

        // Three rebuild requests and one refresh invalidate independent work.
        // startInitial joins pending work without another invalidation.
        expect(invalidations, 4);

        executor.release(0);

        await _withinAll([first, second, third, initial, refresh]);

        expect(executor.calls, 1);
        expect(executor.finished[0].isCompleted, isTrue);
      });

      test(
        'starts a new operation once the previous one has completed',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          final _ControlledExecutor executor = _ControlledExecutor(2);

          _registerCleanup(manager, executor);

          final Future<void> first = manager.startInitial(executor.call);
          final int firstToken = await _within(executor.started[0].future);
          executor.release(0);
          await _within(first);

          final Future<void> second = manager.startInitial(executor.call);
          final int secondToken = await _within(executor.started[1].future);
          executor.release(1);
          await _within(second);

          expect(executor.reasons, [
            AsyncBuildReason.initial,
            AsyncBuildReason.initial,
          ]);
          expect(manager.isCurrent(firstToken), isFalse);
          expect(manager.isCurrent(secondToken), isTrue);
        },
      );

      test('does not start an initial operation when its invalidator disposes the manager', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        addTearDown(manager.dispose);

        int executionCount = 0;

        // Simulate disposal between the initial lifecycle check and start.
        manager.bindOperationInvalidator(manager.dispose);

        await manager
            .startInitial((_, _) async {
              executionCount++;
            })
            .timeout(_testTimeout);

        expect(executionCount, 0);
      });
      test(
        'propagates an error when an operation completed before a stop',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          addTearDown(manager.dispose);

          final Completer<void> completer = Completer<void>();
          final StateError error = StateError('Build failed');

          final Future<void> waiting = manager.startInitial(
            (_, _) => completer.future,
          );

          completer.completeError(error, StackTrace.current);

          // Queue the stop after the operation's execution continuation,
          // but before the waiting caller's continuation.
          scheduleMicrotask(manager.stop);

          await expectLater(waiting, throwsA(same(error)));
        },
      );
      test('disposal releases active and pending waiters and prevents '
          'scheduled work from starting', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        // The replacement is pending; its scheduled microtask has not run yet.
        final Future<void> pending = manager.rebuild(executor.call);

        manager.dispose();

        await _withinAll([initial, pending]);

        expect(manager.isCurrent(token), isFalse);
        expect(executor.calls, 1);

        // Every subsequent entry point is a no-op.
        await _within(manager.startInitial(executor.call));
        await _within(manager.refresh(executor.call));
        await _within(manager.rebuild(executor.call));

        expect(executor.calls, 1);

        // Disposing the manager releases waiters but doesn't cancel the
        // underlying asynchronous executor.
        expect(executor.finished[0].isCompleted, isFalse);

        executor.release(0);
        await _within(executor.finished[0].future);

        expect(executor.finished[0].isCompleted, isTrue);
      });
    });

    group('rebuild', () {
      test(
        'defers execution to a microtask and uses the rebuild reason',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          final _ControlledExecutor executor = _ControlledExecutor(1);

          _registerCleanup(manager, executor);

          final Future<void> rebuild = manager.rebuild(executor.call);

          expect(executor.calls, 0);

          final int token = await _within(executor.started[0].future);

          expect(executor.reasons, [AsyncBuildReason.rebuild]);
          expect(manager.isCurrent(token), isTrue);

          executor.release(0);
          await _within(rebuild);
        },
      );

      test('coalesces pending rebuilds and joins the same operation from '
          'initial and refresh requests', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        int invalidations = 0;
        manager.bindOperationInvalidator(() => invalidations++);

        final Future<void> first = manager.rebuild(executor.call);
        final Future<void> second = manager.rebuild(executor.call);
        final Future<void> third = manager.rebuild(executor.call);

        // Rebuild execution is deferred to a microtask.
        expect(executor.calls, 0);

        final Future<void> initial = manager.startInitial(executor.call);
        final Future<void> refresh = manager.refresh(executor.call);

        final int token = await _within(executor.started[0].future);

        expect(executor.calls, 1);
        expect(executor.reasons, [AsyncBuildReason.rebuild]);

        // The pending operation must use the newest generation.
        expect(manager.isCurrent(token), isTrue);

        // Three rebuild requests and one refresh invalidate independent work.
        // startInitial joins pending work without another invalidation.
        expect(invalidations, 4);

        executor.release(0);

        await _withinAll([first, second, third, initial, refresh]);

        expect(executor.calls, 1);
        expect(executor.finished[0].isCompleted, isTrue);
      });

      test('all waiters follow successive replacements without waiting for '
          'outdated work to finish', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(3);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int initialToken = await _within(executor.started[0].future);

        // Refresh joins the active initial operation.
        final Future<void> refresh = manager.refresh(executor.call);

        // Build B replaces A.
        final Future<void> rebuildB = manager.rebuild(executor.call);
        final int tokenB = await _within(executor.started[1].future);

        expect(manager.isCurrent(initialToken), isFalse);
        expect(manager.isCurrent(tokenB), isTrue);

        // Build C replaces B before B finishes.
        final Future<void> rebuildC = manager.rebuild(executor.call);
        final int tokenC = await _within(executor.started[2].future);

        expect(manager.isCurrent(tokenB), isFalse);
        expect(manager.isCurrent(tokenC), isTrue);

        expect(executor.calls, 3);
        expect(executor.reasons, [
          AsyncBuildReason.initial,
          AsyncBuildReason.rebuild,
          AsyncBuildReason.rebuild,
        ]);

        // Complete only C. A and B remain blocked.
        executor.release(2);

        await _withinAll([initial, refresh, rebuildB, rebuildC]);

        expect(executor.finished[0].isCompleted, isFalse);
        expect(executor.finished[1].isCompleted, isFalse);
        expect(executor.finished[2].isCompleted, isTrue);

        // Allow obsolete operations to finish their cleanup.
        executor.release(0);
        executor.release(1);

        await _withinAll(executor.finishedFutures);
      });

      test(
        'obsolete operations settling do not release waiters early',
        () async {
          for (final bool obsoleteFails in [false, true]) {
            final AsyncBuildManager manager = AsyncBuildManager();
            final _ControlledExecutor executor = _ControlledExecutor(2);

            _registerCleanup(manager, executor);

            bool initialDone = false;

            final Future<void> initial = manager.startInitial(executor.call);

            // Observe completion without creating an unhandled derived error.
            initial.then<void>(
              (_) => initialDone = true,
              onError: (Object _, StackTrace _) {},
            );

            await _within(executor.started[0].future);

            final Future<void> rebuild = manager.rebuild(executor.call);
            await _within(executor.started[1].future);

            // A is obsolete, while replacement B remains blocked.
            if (obsoleteFails) {
              executor.fail(
                0,
                StateError('Obsolete operation failed'),
                StackTrace.current,
              );
            } else {
              executor.release(0);
            }

            await _within(executor.finished[0].future);

            // Give the awakened waiters an event-loop turn to process A's completion.
            await Future<void>.delayed(Duration.zero);

            expect(
              initialDone,
              isFalse,
              reason: 'The initial waiter must keep waiting for replacement B.',
            );

            // B is the current operation; its completion releases both waiters.
            executor.release(1);

            await _withinAll([initial, rebuild]);

            expect(initialDone, isTrue);
            expect(executor.finished[1].isCompleted, isTrue);
          }
        },
      );

      test(
        'ignores an obsolete build failure when its replacement succeeds',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          final _ControlledExecutor executor = _ControlledExecutor(2);

          _registerCleanup(manager, executor);

          final Future<void> initial = manager.startInitial(executor.call);
          await _within(executor.started[0].future);

          final Future<void> rebuild = manager.rebuild(executor.call);
          await _within(executor.started[1].future);

          // A fails after B has replaced it.
          executor.fail(
            0,
            StateError('Obsolete build failed'),
            StackTrace.current,
          );

          await _within(executor.finished[0].future);

          // B succeeds. Neither waiting caller should receive A's error.
          executor.release(1);

          await _withinAll([initial, rebuild]);

          expect(executor.calls, 2);
          expect(executor.finished[1].isCompleted, isTrue);
        },
      );

      test('propagates a current initial failure to all joined callers and '
          'allows a subsequent refresh to recover', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        final StateError expectedError = StateError('Initial build failed');
        final StackTrace expectedStackTrace = StackTrace.current;

        // Attach the first error handler immediately.
        final Future<_CapturedFailure> initialFailure = _captureFailure(
          manager.startInitial(executor.call),
        );

        final int initialToken = await _within(executor.started[0].future);

        // These callers join the same active initial operation.
        final Future<_CapturedFailure> secondInitialFailure = _captureFailure(
          manager.startInitial(executor.call),
        );
        final Future<_CapturedFailure> refreshFailure = _captureFailure(
          manager.refresh(executor.call),
        );

        executor.fail(0, expectedError, expectedStackTrace);

        final List<_CapturedFailure> failures = await _within(
          Future.wait<_CapturedFailure>([
            initialFailure,
            secondInitialFailure,
            refreshFailure,
          ]),
        );

        expect(manager.isCurrent(initialToken), isTrue);

        for (final _CapturedFailure failure in failures) {
          expect(failure.error, same(expectedError));
          expect(failure.stackTrace, same(expectedStackTrace));
        }

        expect(executor.finished[0].isCompleted, isTrue);

        // The failed operation must not remain active and block a new refresh.
        final Future<void> recovery = manager.refresh(executor.call);
        final int recoveryToken = await _within(executor.started[1].future);

        expect(executor.calls, 2);
        expect(executor.reasons, [
          AsyncBuildReason.initial,
          AsyncBuildReason.refresh,
        ]);
        expect(manager.isCurrent(recoveryToken), isTrue);

        executor.release(1);

        await _within(recovery);

        expect(executor.finished[1].isCompleted, isTrue);
      });

      test('propagates a replacement failure with its original stack trace '
          'without waiting for obsolete work', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        final StateError expectedError = StateError('Replacement build failed');
        final StackTrace expectedStackTrace = StackTrace.current;

        final Future<_CapturedFailure> initialFailure = _captureFailure(
          manager.startInitial(executor.call),
        );

        await _within(executor.started[0].future);

        final Future<_CapturedFailure> refreshFailure = _captureFailure(
          manager.refresh(executor.call),
        );

        final Future<_CapturedFailure> rebuildFailure = _captureFailure(
          manager.rebuild(executor.call),
        );

        await _within(executor.started[1].future);

        // A is obsolete. B is current and fails.
        executor.fail(1, expectedError, expectedStackTrace);

        // All three handlers were attached before the replacement failed.
        final List<_CapturedFailure> failures = await _within(
          Future.wait<_CapturedFailure>([
            initialFailure,
            refreshFailure,
            rebuildFailure,
          ]),
        );

        for (final _CapturedFailure failure in failures) {
          expect(failure.error, same(expectedError));
          expect(failure.stackTrace, same(expectedStackTrace));
        }

        // B's failure releases the waiters even while A remains blocked.
        expect(executor.finished[0].isCompleted, isFalse);
        expect(executor.finished[1].isCompleted, isTrue);

        executor.release(0);
        await _within(executor.finished[0].future);
      });

      test(
        'completes a pending rebuild when its invalidator disposes the manager',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          addTearDown(manager.dispose);

          int executionCount = 0;

          // Simulate re-entrant disposal during rebuild invalidation.
          manager.bindOperationInvalidator(manager.dispose);

          final Future<void> rebuildFuture = manager.rebuild((_, _) async {
            executionCount++;
          });

          await rebuildFuture.timeout(_testTimeout);

          // Allow the scheduled rebuild microtask to execute.
          await Future<void>.delayed(Duration.zero);

          expect(executionCount, 0);
        },
      );

      test('does not start an initial operation when its invalidator disposes the manager', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        addTearDown(manager.dispose);

        int executionCount = 0;

        // Simulate disposal between the initial lifecycle check and start.
        manager.bindOperationInvalidator(manager.dispose);

        await manager
            .startInitial((_, _) async {
              executionCount++;
            })
            .timeout(_testTimeout);

        expect(executionCount, 0);
      });
      test(
        'propagates an error when an operation completed before a stop',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          addTearDown(manager.dispose);

          final Completer<void> completer = Completer<void>();
          final StateError error = StateError('Build failed');

          final Future<void> waiting = manager.startInitial(
            (_, _) => completer.future,
          );

          completer.completeError(error, StackTrace.current);

          // Queue the stop after the operation's execution continuation,
          // but before the waiting caller's continuation.
          scheduleMicrotask(manager.stop);

          await expectLater(waiting, throwsA(same(error)));
        },
      );
      test('disposal releases active and pending waiters and prevents '
          'scheduled work from starting', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        // The replacement is pending; its scheduled microtask has not run yet.
        final Future<void> pending = manager.rebuild(executor.call);

        manager.dispose();

        await _withinAll([initial, pending]);

        expect(manager.isCurrent(token), isFalse);
        expect(executor.calls, 1);

        // Every subsequent entry point is a no-op.
        await _within(manager.startInitial(executor.call));
        await _within(manager.refresh(executor.call));
        await _within(manager.rebuild(executor.call));

        expect(executor.calls, 1);

        // Disposing the manager releases waiters but doesn't cancel the
        // underlying asynchronous executor.
        expect(executor.finished[0].isCompleted, isFalse);

        executor.release(0);
        await _within(executor.finished[0].future);

        expect(executor.finished[0].isCompleted, isTrue);
      });
    });

    group('refresh', () {
      test('starts a refresh operation when no work is running', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> refresh = manager.refresh(executor.call);
        final int token = await _within(executor.started[0].future);

        expect(executor.reasons, [AsyncBuildReason.refresh]);
        expect(manager.isCurrent(token), isTrue);

        executor.release(0);
        await _within(refresh);
      });

      test('joins a running operation instead of starting another', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> refresh = manager.refresh(executor.call);
        await _within(executor.started[0].future);

        final Future<void> joined = manager.refresh(executor.call);

        executor.release(0);
        await _withinAll([refresh, joined]);

        expect(executor.calls, 1);
      });

      test('a fresh refresh follows a rebuild that supersedes it', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        // No work exists, so refresh starts its own operation.
        final Future<void> refresh = manager.refresh(executor.call);
        final int refreshToken = await _within(executor.started[0].future);

        expect(executor.reasons, [AsyncBuildReason.refresh]);
        expect(manager.isCurrent(refreshToken), isTrue);

        // The rebuild replaces the running refresh.
        final Future<void> rebuild = manager.rebuild(executor.call);
        final int rebuildToken = await _within(executor.started[1].future);

        expect(manager.isCurrent(refreshToken), isFalse);
        expect(manager.isCurrent(rebuildToken), isTrue);

        // Completing the replacement releases both callers; the original
        // refresh operation is deliberately left unresolved.
        executor.release(1);

        await _withinAll([refresh, rebuild]);

        expect(executor.finished[0].isCompleted, isFalse);
        expect(executor.finished[1].isCompleted, isTrue);

        executor.release(0);
        await _withinAll(executor.finishedFutures);
      });

      test('propagates a current initial failure to all joined callers and '
          'allows a subsequent refresh to recover', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        final StateError expectedError = StateError('Initial build failed');
        final StackTrace expectedStackTrace = StackTrace.current;

        // Attach the first error handler immediately.
        final Future<_CapturedFailure> initialFailure = _captureFailure(
          manager.startInitial(executor.call),
        );

        final int initialToken = await _within(executor.started[0].future);

        // These callers join the same active initial operation.
        final Future<_CapturedFailure> secondInitialFailure = _captureFailure(
          manager.startInitial(executor.call),
        );
        final Future<_CapturedFailure> refreshFailure = _captureFailure(
          manager.refresh(executor.call),
        );

        executor.fail(0, expectedError, expectedStackTrace);

        final List<_CapturedFailure> failures = await _within(
          Future.wait<_CapturedFailure>([
            initialFailure,
            secondInitialFailure,
            refreshFailure,
          ]),
        );

        expect(manager.isCurrent(initialToken), isTrue);

        for (final _CapturedFailure failure in failures) {
          expect(failure.error, same(expectedError));
          expect(failure.stackTrace, same(expectedStackTrace));
        }

        expect(executor.finished[0].isCompleted, isTrue);

        // The failed operation must not remain active and block a new refresh.
        final Future<void> recovery = manager.refresh(executor.call);
        final int recoveryToken = await _within(executor.started[1].future);

        expect(executor.calls, 2);
        expect(executor.reasons, [
          AsyncBuildReason.initial,
          AsyncBuildReason.refresh,
        ]);
        expect(manager.isCurrent(recoveryToken), isTrue);

        executor.release(1);

        await _within(recovery);

        expect(executor.finished[1].isCompleted, isTrue);
      });
    });

    group('waitForCurrent', () {
      test('returns null when nothing is pending or running', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        expect(manager.waitForCurrent(), isNull);

        final Future<void> refresh = manager.refresh(executor.call);
        executor.release(0);
        await _within(refresh);

        expect(manager.waitForCurrent(), isNull);
        expect(executor.calls, 1);
      });

      test('waits for a running operation, without invalidating', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        manager.refresh(executor.call).ignore();
        int invalidations = 0;
        manager.bindOperationInvalidator(() => invalidations++);

        final Future<void> waiting = manager.waitForCurrent()!;
        executor.release(0);
        await _within(waiting);

        expect(executor.finished[0].isCompleted, isTrue);
        expect(executor.calls, 1);
        expect(invalidations, 0);
      });

      test('waits for a requested rebuild that has not started', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        expect(manager.hasPendingRebuild, isFalse);
        manager.rebuild(executor.call).ignore();
        expect(manager.hasPendingRebuild, isTrue);
        expect(executor.calls, 0);

        final Future<void> waiting = manager.waitForCurrent()!;
        await _within(executor.started[0].future);
        expect(manager.hasPendingRebuild, isFalse);
        executor.release(0);
        await _within(waiting);

        expect(executor.calls, 1);
      });

      test('follows a replacement and propagates its failure', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        manager.refresh(executor.call).ignore();
        final Future<_CapturedFailure> waiting = _captureFailure(
          manager.waitForCurrent()!,
        );
        manager.rebuild(executor.call).ignore();
        await _within(executor.started[1].future);

        final StateError error = StateError('Replacement failed');
        final StackTrace stackTrace = StackTrace.current;
        executor.fail(1, error, stackTrace);

        final _CapturedFailure failure = await waiting;
        expect(failure.error, same(error));
        expect(failure.stackTrace.toString(), stackTrace.toString());
      });

      test('returns null after a stop and after disposal', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        manager.refresh(executor.call).ignore();
        manager.stop();
        expect(manager.waitForCurrent(), isNull);

        manager.refresh(executor.call).ignore();
        manager.dispose();
        expect(manager.waitForCurrent(), isNull);
      });
    });

    group('stop', () {
      test('releases waiting callers without an error', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        manager.stop();

        await _within(initial);

        expect(manager.isCurrent(token), isFalse);
        expect(executor.finished[0].isCompleted, isFalse);
      });

      test('ignores a failure of work it has stopped', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        await _within(executor.started[0].future);

        manager.stop();
        executor.fail(
          0,
          StateError('Stopped build failed'),
          StackTrace.current,
        );

        await _within(initial);
        await _within(executor.finished[0].future);
      });

      test('can be called repeatedly while work is running', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        manager
          ..stop()
          ..stop();

        await _within(initial);

        expect(manager.isCurrent(token), isFalse);
      });

      test('cancels a pending rebuild before it starts', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> rebuild = manager.rebuild(executor.call);

        manager.stop();

        await _within(rebuild);
        await Future<void>.delayed(Duration.zero);

        expect(executor.calls, 0);
      });

      test('invokes the operation invalidator', () {
        final AsyncBuildManager manager = AsyncBuildManager();
        addTearDown(manager.dispose);

        int invalidations = 0;
        manager
          ..bindOperationInvalidator(() => invalidations++)
          ..stop();

        expect(invalidations, 1);
      });

      test('allows new work to start afterwards', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        await _within(executor.started[0].future);

        manager.stop();
        await _within(initial);

        final Future<void> refresh = manager.refresh(executor.call);
        final int token = await _within(executor.started[1].future);

        expect(executor.reasons.last, AsyncBuildReason.refresh);
        expect(manager.isCurrent(token), isTrue);

        executor.release(1);
        await _within(refresh);
      });

      test(
        'propagates an error when an operation completed before a stop',
        () async {
          final AsyncBuildManager manager = AsyncBuildManager();
          addTearDown(manager.dispose);

          final Completer<void> completer = Completer<void>();
          final StateError error = StateError('Build failed');

          final Future<void> waiting = manager.startInitial(
            (_, _) => completer.future,
          );

          completer.completeError(error, StackTrace.current);

          // Queue the stop after the operation's execution continuation,
          // but before the waiting caller's continuation.
          scheduleMicrotask(manager.stop);

          await expectLater(waiting, throwsA(same(error)));
        },
      );
      test('disposal releases active and pending waiters and prevents '
          'scheduled work from starting', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        // The replacement is pending; its scheduled microtask has not run yet.
        final Future<void> pending = manager.rebuild(executor.call);

        manager.dispose();

        await _withinAll([initial, pending]);

        expect(manager.isCurrent(token), isFalse);
        expect(executor.calls, 1);

        // Every subsequent entry point is a no-op.
        await _within(manager.startInitial(executor.call));
        await _within(manager.refresh(executor.call));
        await _within(manager.rebuild(executor.call));

        expect(executor.calls, 1);

        // Disposing the manager releases waiters but doesn't cancel the
        // underlying asynchronous executor.
        expect(executor.finished[0].isCompleted, isFalse);

        executor.release(0);
        await _within(executor.finished[0].future);

        expect(executor.finished[0].isCompleted, isTrue);
      });

      test('does nothing after disposal', () {
        final AsyncBuildManager manager = AsyncBuildManager();

        int invalidations = 0;
        manager
          ..bindOperationInvalidator(() => invalidations++)
          ..dispose()
          ..stop();

        expect(invalidations, 0);
      });
    });

    group('invalidate', () {
      late AsyncBuildManager manager;
      late _ControlledExecutor executor;

      setUp(() {
        manager = AsyncBuildManager();
        executor = _ControlledExecutor(3);
        _registerCleanup(manager, executor);
      });

      test(
        'starts nothing, and leaves the running operation current',
        () async {
          int invalidations = 0;
          manager.startInitial(executor.call).ignore();
          manager
            ..bindOperationInvalidator(() => invalidations++)
            ..invalidate();
          await Future<void>.delayed(Duration.zero);

          expect(executor.calls, 1);
          expect(manager.isCurrent(executor.tokens.single), isTrue);
          expect(invalidations, 1);
        },
      );

      test('lets the next refresh replace the running operation', () async {
        final Future<void> initial = manager.startInitial(executor.call);
        manager.invalidate();

        final Future<void> refresh = manager.refresh(executor.call);
        expect(manager.isCurrent(executor.tokens.single), isFalse);
        expect(manager.hasPendingOperation, isTrue);
        expect(manager.hasPendingRebuild, isFalse);
        await _within(executor.started[1].future);
        executor.release(1);
        await _withinAll([initial, refresh]);

        expect(executor.reasons, [
          AsyncBuildReason.initial,
          AsyncBuildReason.refresh,
        ]);
        expect(executor.finished[0].isCompleted, isFalse);
      });

      test('applies to one refresh only', () async {
        manager
          ..refresh(executor.call).ignore()
          ..invalidate()
          ..refresh(executor.call).ignore();
        await _within(executor.started[1].future);

        manager.refresh(executor.call).ignore();
        await Future<void>.delayed(Duration.zero);

        expect(executor.calls, 2);
      });

      test('applies to no refresh after a stop', () {
        manager
          ..refresh(executor.call).ignore()
          ..invalidate()
          ..stop()
          ..refresh(executor.call).ignore();

        // Starts at once, because there is no work to replace.
        expect(executor.calls, 2);
        expect(manager.hasPendingOperation, isFalse);
      });

      test('applies to no refresh after a rebuild has started', () async {
        manager
          ..refresh(executor.call).ignore()
          ..invalidate()
          ..rebuild(executor.call).ignore();
        await _within(executor.started[1].future);

        manager.refresh(executor.call).ignore();
        await Future<void>.delayed(Duration.zero);

        expect(executor.calls, 2);
      });

      test('gives a pending refresh the reason of a later rebuild', () async {
        manager
          ..invalidate()
          ..refresh(executor.call).ignore()
          ..rebuild(executor.call).ignore();
        expect(manager.hasPendingRebuild, isTrue);
        await _within(executor.started[0].future);

        expect(executor.reasons, [AsyncBuildReason.rebuild]);
      });

      test('does nothing after disposal', () {
        int invalidations = 0;
        manager
          ..bindOperationInvalidator(() => invalidations++)
          ..dispose()
          ..invalidate();

        expect(invalidations, 0);
      });
    });

    group('hasStarted', () {
      late AsyncBuildManager manager;
      late _ControlledExecutor executor;

      setUp(() {
        manager = AsyncBuildManager();
        executor = _ControlledExecutor(2);
        _registerCleanup(manager, executor);
      });

      test('is false again after a stop', () {
        expect(manager.hasStarted, isFalse);
        manager.startInitial(executor.call).ignore();
        expect(manager.hasStarted, isTrue);

        manager.stop();

        expect(manager.hasStarted, isFalse);
      });

      test('stays as it is when work is abandoned', () async {
        manager.abandon();
        expect(manager.hasStarted, isFalse);

        final Future<void> initial = manager.startInitial(executor.call);
        manager.abandon();
        await _within(initial);

        expect(manager.hasStarted, isTrue);
        expect(manager.isCurrent(executor.tokens.single), isFalse);
      });
    });

    group('bindOperationInvalidator', () {
      test('invokes the currently registered invalidator for each accepted '
          'request and permits rebinding', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(3);

        _registerCleanup(manager, executor);

        int firstInvalidatorCalls = 0;
        int secondInvalidatorCalls = 0;

        manager.bindOperationInvalidator(() => firstInvalidatorCalls++);

        final Future<void> initial = manager.startInitial(executor.call);
        await _within(executor.started[0].future);
        executor.release(0);
        await _within(initial);

        manager.bindOperationInvalidator(() => secondInvalidatorCalls++);

        final Future<void> refresh = manager.refresh(executor.call);
        await _within(executor.started[1].future);
        executor.release(1);
        await _within(refresh);

        final Future<void> rebuild = manager.rebuild(executor.call);
        await _within(executor.started[2].future);
        executor.release(2);
        await _within(rebuild);

        expect(firstInvalidatorCalls, 1);
        expect(secondInvalidatorCalls, 2);
      });
    });

    group('dispose', () {
      test('disposal releases active and pending waiters and prevents '
          'scheduled work from starting', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        // The replacement is pending; its scheduled microtask has not run yet.
        final Future<void> pending = manager.rebuild(executor.call);

        manager.dispose();

        await _withinAll([initial, pending]);

        expect(manager.isCurrent(token), isFalse);
        expect(executor.calls, 1);

        // Every subsequent entry point is a no-op.
        await _within(manager.startInitial(executor.call));
        await _within(manager.refresh(executor.call));
        await _within(manager.rebuild(executor.call));

        expect(executor.calls, 1);

        // Disposing the manager releases waiters but doesn't cancel the
        // underlying asynchronous executor.
        expect(executor.finished[0].isCompleted, isFalse);

        executor.release(0);
        await _within(executor.finished[0].future);

        expect(executor.finished[0].isCompleted, isTrue);
      });

      test('disposal releases callers waiting on a replacement', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(2);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        await _within(executor.started[0].future);

        final Future<void> rebuild = manager.rebuild(executor.call);
        await _within(executor.started[1].future);

        // Allow the initial waiter to process the supersession and follow B.
        await Future<void>.delayed(Duration.zero);

        manager.dispose();

        await _withinAll([initial, rebuild]);

        // Disposal releases the waiters, but doesn't cancel underlying work.
        expect(executor.finished[0].isCompleted, isFalse);
        expect(executor.finished[1].isCompleted, isFalse);

        executor.releaseAll();
        await _withinAll(executor.finishedFutures);
      });

      test('suppresses a late executor failure after disposal has already '
          'completed its operation', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> operation = manager.startInitial(executor.call);

        await _within(executor.started[0].future);

        manager.dispose();

        // Disposal completes the waiting operation successfully.
        await _within(operation);

        // The underlying executor fails only after its caller has been released.
        executor.fail(
          0,
          StateError('Late failure after disposal'),
          StackTrace.current,
        );

        // The executor catches the failure through _executeOperation; its
        // attempt to complete the already-completed operation is a no-op.
        await _within(executor.finished[0].future);

        expect(executor.calls, 1);
        expect(executor.finished[0].isCompleted, isTrue);
      });

      test('makes every token outdated', () async {
        final AsyncBuildManager manager = AsyncBuildManager();
        final _ControlledExecutor executor = _ControlledExecutor(1);

        _registerCleanup(manager, executor);

        final Future<void> initial = manager.startInitial(executor.call);
        final int token = await _within(executor.started[0].future);

        manager.dispose();
        await _within(initial);

        expect(manager.isCurrent(token), isFalse);
        expect(manager.isCurrent(token + 1), isFalse);
      });

      test('can be called more than once', () {
        final AsyncBuildManager manager = AsyncBuildManager()..dispose();

        expect(manager.dispose, returnsNormally);
      });
    });
  });
}
