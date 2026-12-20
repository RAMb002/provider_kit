import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/recording_observer.dart';
import 'support/test_error.dart';

void main() {
  group('Mutation.whenOutdated', () {
    group('completes when the execution', () {
      test('is replaced by a newer one', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> firstRun = mutation.run(() {
          outdated.watch(mutation.whenOutdated);
          return first.future;
        });
        await flushMicrotasks();
        expect(outdated.isCompleted, isFalse);

        await mutation.run(() async => 2);
        await flushMicrotasks();
        expect(outdated.isCompleted, isTrue);

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
      });

      test('is reset', () async {
        final Completer<void> release = Completer<void>();
        final Mutation<int> mutation = createMutation<int>();
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> run = mutation.run(() async {
          outdated.watch(mutation.whenOutdated);
          await release.future;
          return 1;
        });
        mutation.reset();
        await flushMicrotasks();

        expect(outdated.isCompleted, isTrue);
        release.complete();
        expectIgnored(await run, MutationIgnoreReason.reset);
      });

      test('is disposed', () async {
        final Completer<void> release = Completer<void>();
        final Mutation<int> mutation = Mutation<int>();
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> run = mutation.run(() async {
          outdated.watch(mutation.whenOutdated);
          await release.future;
          return 1;
        });
        mutation.dispose();
        await flushMicrotasks();

        expect(outdated.isCompleted, isTrue);
        release.complete();
        expectIgnored(await run, MutationIgnoreReason.disposed);
      });

      test('was already outdated when it is read', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> resumed = Completer<void>();
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> run = mutation.run(() async {
          await resumed.future;
          outdated.watch(mutation.whenOutdated);
          return 1;
        });
        mutation.reset();
        resumed.complete();
        await flushMicrotasks();

        expect(outdated.isCompleted, isTrue);
        expectIgnored(await run, MutationIgnoreReason.reset);
      });
    });

    group('does not complete', () {
      test('once the outcome is committed', () async {
        final Mutation<int> mutation = createMutation<int>();
        final _Outdated outdated = _Outdated();

        await mutation.run(
          () async {
            outdated.watch(mutation.whenOutdated);
            return 1;
          },
          // The outcome is already committed when its callback resets.
          onSuccess: (_) => mutation.reset(),
        );
        await flushMicrotasks();

        expect(outdated.isCompleted, isFalse);
      });

      test('for an execution that is still current', () async {
        final Mutation<int> mutation = createMutation<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        final _Outdated firstOutdated = _Outdated();
        final _Outdated secondOutdated = _Outdated();

        final Future<MutationResult<int>> firstRun = mutation.run(() {
          firstOutdated.watch(mutation.whenOutdated);
          return first.future;
        });
        final MutationResult<int> second = await mutation.run(() async {
          secondOutdated.watch(mutation.whenOutdated);
          return 2;
        });
        await flushMicrotasks();

        expect(second, isA<MutationSucceeded<int>>());
        expect(firstOutdated.isCompleted, isTrue);
        expect(secondOutdated.isCompleted, isFalse);

        first.complete(1);
        await firstRun;
      });
    });

    group('is released when the execution ends', () {
      test('so work that outlives it gets a new future', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> runEnded = Completer<void>();
        final Completer<Future<void>> lateRead = Completer<Future<void>>();
        late final Future<void> readDuringRun;

        await mutation.run(() async {
          readDuringRun = mutation.whenOutdated;
          // Stands in for a timer started by the action that outlives it.
          unawaited(
            runEnded.future.then(
              (void _) => lateRead.complete(mutation.whenOutdated),
            ),
          );
          return 1;
        });
        runEnded.complete();
        final Future<void> readAfterRun = await lateRead.future;

        // The future read during the run, and what was attached to it, is
        // no longer kept by the signal.
        expect(readAfterRun, isNot(same(readDuringRun)));
      });

      test('and a later read never completes', () async {
        final Mutation<int> mutation = createMutation<int>();
        final Completer<void> runEnded = Completer<void>();
        final Completer<Future<void>> lateRead = Completer<Future<void>>();
        final _Outdated outdated = _Outdated();

        await mutation.run(() async {
          unawaited(
            runEnded.future.then(
              (void _) => lateRead.complete(mutation.whenOutdated),
            ),
          );
          return 1;
        });
        runEnded.complete();
        outdated.watch(await lateRead.future);
        mutation.reset();
        await flushMicrotasks();

        expect(outdated.isCompleted, isFalse);
      });
    });

    group('is available', () {
      test('after awaits and in the functions the action calls', () async {
        final Completer<void> release = Completer<void>();
        final Mutation<int> mutation = createMutation<int>();
        final _Outdated outdated = _Outdated();

        Future<int> fetch() async {
          await Future<void>.delayed(Duration.zero);
          outdated.watch(mutation.whenOutdated);
          await release.future;
          return 1;
        }

        final Future<MutationResult<int>> run = mutation.run(() async {
          await Future<void>.delayed(Duration.zero);
          return fetch();
        });
        await flushMicrotasks();
        await flushMicrotasks();
        mutation.reset();
        await flushMicrotasks();

        expect(outdated.isCompleted, isTrue);
        release.complete();
        expectIgnored(await run, MutationIgnoreReason.reset);
      });

      test('separately for each mutation when actions are nested', () async {
        final Completer<void> release = Completer<void>();
        final Mutation<int> outer = createMutation<int>();
        final Mutation<int> inner = createMutation<int>();
        final _Outdated outerOutdated = _Outdated();
        final _Outdated innerOutdated = _Outdated();
        final _Outdated outerFromInner = _Outdated();

        final Future<MutationResult<int>> outerRun = outer.run(() async {
          outerOutdated.watch(outer.whenOutdated);

          await inner.run(() async {
            innerOutdated.watch(inner.whenOutdated);
            outerFromInner.watch(outer.whenOutdated);
            return 2;
          });

          await release.future;
          return 1;
        });
        await flushMicrotasks();
        outer.reset();
        await flushMicrotasks();

        expect(outerOutdated.isCompleted, isTrue);
        expect(outerFromInner.isCompleted, isTrue);
        expect(innerOutdated.isCompleted, isFalse);
        release.complete();
        expectIgnored(await outerRun, MutationIgnoreReason.reset);
      });
    });

    group('throws a StateError', () {
      test('outside an action', () {
        final Mutation<int> mutation = createMutation<int>();

        expect(
          () => mutation.whenOutdated,
          throwsA(
            isA<StateError>().having(
              (StateError error) => error.message,
              'message',
              'Mutation<int>.whenOutdated is only available inside the '
                  'action passed to run().',
            ),
          ),
        );
      });

      test('in the callbacks of run', () async {
        final Mutation<int> mutation = createMutation<int>();
        Object? callbackError;

        await mutation.run(
          () async => 1,
          onSuccess: (_) {
            try {
              mutation.whenOutdated;
            } catch (error) {
              callbackError = error;
            }
          },
        );

        expect(callbackError, isA<StateError>());
      });

      test('for another mutation than the one running', () async {
        final Mutation<int> running = createMutation<int>();
        final Mutation<int> other = createMutation<int>();
        Object? actionError;

        await running.run(() async {
          try {
            other.whenOutdated;
          } catch (error) {
            actionError = error;
          }
          return 1;
        });

        expect(actionError, isA<StateError>());
      });
    });

    group('cancelled work', () {
      test('completes as ignored, not errored, when it throws', () async {
        final RecordingObserver observer = RecordingObserver().install();
        final Mutation<int> mutation = createMutation<int>();
        int errorCalls = 0;

        final Future<MutationResult<int>> run = mutation.run(() async {
          // Stands in for a request that throws once it is cancelled.
          await mutation.whenOutdated;
          throw const TestError('Cancelled.');
        }, onError: (_, _) => errorCalls++);
        mutation.reset();

        expectIgnored(await run, MutationIgnoreReason.reset);
        expect(mutation.isIdle, isTrue);
        expect(errorCalls, 0);
        expect(observer.errors, isEmpty);
      });
    });

    group('with a MutationGroup', () {
      test('belongs to the mutation of each key', () async {
        final MutationGroup<int> group = createGroup<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Completer<int> first = Completer<int>();
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> firstRun = group('a').run(() {
          outdated.watch(group('a').whenOutdated);
          return first.future;
        });

        await group('b').run(() async => 2);
        await flushMicrotasks();
        expect(outdated.isCompleted, isFalse);

        await group('a').run(() async => 3);
        await flushMicrotasks();
        expect(outdated.isCompleted, isTrue);

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
      });

      test('completes when the group disposes the key', () async {
        final Completer<void> release = Completer<void>();
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('a');
        final _Outdated outdated = _Outdated();

        final Future<MutationResult<int>> run = mutation.run(() async {
          outdated.watch(mutation.whenOutdated);
          await release.future;
          return 1;
        });
        group.dispose('a');
        await flushMicrotasks();

        expect(outdated.isCompleted, isTrue);
        release.complete();
        expectIgnored(await run, MutationIgnoreReason.disposed);
      });

      test('completes for every key when the group is disposed', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Completer<void> release = Completer<void>();
        final _Outdated first = _Outdated();
        final _Outdated second = _Outdated();
        final List<Future<MutationResult<int>>> runs =
            <Future<MutationResult<int>>>[];

        for (final (String key, _Outdated outdated) in <(String, _Outdated)>[
          ('a', first),
          ('b', second),
        ]) {
          final Mutation<int> mutation = group(key);
          runs.add(
            mutation.run(() async {
              outdated.watch(mutation.whenOutdated);
              await release.future;
              return 1;
            }),
          );
        }
        group.dispose();
        await flushMicrotasks();

        expect(first.isCompleted, isTrue);
        expect(second.isCompleted, isTrue);

        release.complete();
        for (final MutationResult<int> result in await Future.wait(runs)) {
          expectIgnored(result, MutationIgnoreReason.disposed);
        }
      });

      test('does not complete when the group disposes a used key', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('a');
        final _Outdated outdated = _Outdated();

        await mutation.run(() async {
          outdated.watch(mutation.whenOutdated);
          return 1;
        });
        // The group disposes the unused success automatically.
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
        expect(outdated.isCompleted, isFalse);
      });
    });
  });
}

/// Records whether a [Mutation.whenOutdated] future completed.
final class _Outdated {
  bool isCompleted = false;

  void watch(Future<void> whenOutdated) {
    unawaited(whenOutdated.then((void _) => isCompleted = true));
  }
}
