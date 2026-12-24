import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/test_error.dart';

void main() {
  tearDown(resetMutationsForTesting);

  group('MutationGroup', () {
    group('construction', () {
      test('keeps no states alive by default', () {
        final MutationGroup<int> group = createGroup<int>();

        expect(group.keepAliveStates, isEmpty);
      });

      test('uses parallel by default', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        final List<MutationResult<int>> results = await Future.wait(
          <Future<MutationResult<int>>>[
            mutation.run(() async => 1),
            mutation.run(() async => 2),
          ],
        );

        expect(group.concurrency, MutationConcurrency.parallel);
        expect(results, everyElement(isA<MutationSucceeded<int>>()));
      });

      test('copies the keepAliveStates set', () async {
        final Set<KeepAliveState> keepAliveStates = <KeepAliveState>{};
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: keepAliveStates,
        );

        keepAliveStates.add(KeepAliveState.success);

        expect(group.keepAliveStates, isEmpty);
        expect(
          () => group.keepAliveStates.add(KeepAliveState.error),
          throwsUnsupportedError,
        );

        final Mutation<int> mutation = group('key');
        await mutation.run(() async => 42);
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('uses the configured default concurrency', () async {
        configureMutations(concurrency: MutationConcurrency.ignoreIfBusy);
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> active = Completer<int>();

        expect(group.concurrency, MutationConcurrency.ignoreIfBusy);

        final Future<MutationResult<int>> activeRun = mutation.run(
          () => active.future,
        );

        expectIgnored(
          await mutation.run(() async => 2),
          MutationIgnoreReason.busy,
        );

        active.complete(1);
        await activeRun;
      });

      test('prefers its own concurrency over the configured one', () async {
        configureMutations(concurrency: MutationConcurrency.ignoreIfBusy);
        final MutationGroup<int> group = createGroup<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Mutation<int> mutation = group('key');
        final Completer<int> first = Completer<int>();
        final List<int> started = <int>[];

        final Future<MutationResult<int>> firstRun = mutation.run(() {
          started.add(1);
          return first.future;
        });
        final Future<MutationResult<int>> secondRun = mutation.run(() async {
          started.add(2);
          return 2;
        });

        expect(started, <int>[1]);

        first.complete(1);
        await firstRun;

        expect(await secondRun, isA<MutationSucceeded<int>>());
        expect(started, <int>[1, 2]);
      });
    });

    group('lookup', () {
      test('creates an idle mutation for a new key', () {
        final MutationGroup<int> group = createGroup<int>();

        final Mutation<int> mutation = group('todo_1');

        expect(mutation.isIdle, isTrue);
        expect(mutation.isDisposed, isFalse);
      });

      test('returns the same mutation for the same key', () {
        final MutationGroup<int> group = createGroup<int>();

        expect(group('todo_1'), same(group('todo_1')));
      });

      test('returns different mutations for different keys', () {
        final MutationGroup<int> group = createGroup<int>();

        expect(group('todo_1'), isNot(same(group('todo_2'))));
      });

      test('keeps keys of different groups independent', () {
        final MutationGroup<int> first = createGroup<int>();
        final MutationGroup<int> second = createGroup<int>();

        expect(first('key'), isNot(same(second('key'))));
      });

      test('supports keys of any type', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group(1);

        expect(group(2), isNot(same(first)));
        expect(group(1), same(first));
        expect(group(const <String>['a']), same(group(const <String>['a'])));
      });

      test('keeps a mutation that was never used', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(group('key'), same(mutation));
      });

      test('keeps each key in its own state', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{
            KeepAliveState.success,
            KeepAliveState.error,
          },
        );
        final Completer<int> pending = Completer<int>();

        await group('one').run(() async => 1);
        final Future<MutationResult<int>> twoRun = group('two')
            .run(() => pending.future);
        await group('three').run(() async => throw const TestError('Failed.'));

        expect(group('one').data, 1);
        expect(group('two').isLoading, isTrue);
        expect(group('three').isError, isTrue);

        pending.complete(2);
        await twoRun;

        expect(group('two').data, 2);
      });
    });

    group('automatic disposal', () {
      test('disposes an idle mutation after its last subscription', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final StateSubscription subscription = mutation.subscribe((_) {});

        await flushMicrotasks();
        expect(mutation.isDisposed, isFalse);

        subscription.cancel();
        expect(mutation.isDisposed, isFalse);

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
      });

      test('replaces a disposed mutation on the next lookup', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group('key');

        first.subscribe((_) {}).cancel();
        await flushMicrotasks();

        final Mutation<int> second = group('key');

        expect(first.isDisposed, isTrue);
        expect(second, isNot(same(first)));
        expect(second.isDisposed, isFalse);
        expect(second.isIdle, isTrue);
      });

      test('keeps a loading mutation without subscriptions', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> action = Completer<int>();

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);

        action.complete(42);
        expect(await run, isA<MutationSucceeded<int>>());

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a loading mutation after its last subscription', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final StateSubscription subscription = mutation.subscribe((_) {});
        final Completer<int> action = Completer<int>();

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        subscription.cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);

        action.complete(1);
        await run;
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('disposes a success after the execution completes', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);

        expect(mutation.isDisposed, isFalse);
        expect(mutation.data, 42);

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
      });

      test('disposes an error after the execution completes', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => throw const TestError('Failed.'));

        expect(mutation.isError, isTrue);

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a subscribed mutation after its execution', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final StateSubscription subscription = mutation.subscribe((_) {});

        await mutation.run(() async => 42);
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);

        subscription.cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a mutation subscribed again before the check', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        mutation.subscribe((_) {}).cancel();
        final StateSubscription subscription = mutation.subscribe((_) {});
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);

        subscription.cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('disposes a mutation whose last subscription is cancelled while '
          'it is notified', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.success},
        );
        final Mutation<int> mutation = group('key');
        await mutation.run(() async => 42);

        late final StateSubscription subscription;
        subscription = mutation.subscribe((_) {
          subscription.cancel();
          // Resetting again replaces this change, which skips the check
          // after it.
          mutation.reset();
        });
        mutation.reset();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a mutation whose other subscription is cancelled while it '
          'is notified', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.success},
        );
        final Mutation<int> mutation = group('key');
        await mutation.run(() async => 42);

        late final StateSubscription cancelled;
        cancelled = mutation.subscribe((_) => cancelled.cancel());
        final StateSubscription kept = mutation.subscribe((_) {});
        mutation.reset();
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);

        kept.cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a success subscribed to before the check', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);
        final StateSubscription subscription = mutation.subscribe((_) {});
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(group('key'), same(mutation));

        subscription.cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a mutation while another execution is active', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> first = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        await mutation.run(() async => 2);
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(mutation.isSuccess, isTrue);

        first.complete(1);
        await firstRun;
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a mutation until its queue completes', () async {
        final MutationGroup<int> group = createGroup<int>(
          concurrency: MutationConcurrency.queue,
        );
        final Mutation<int> mutation = group('key');
        final Completer<int> first = Completer<int>();
        final Completer<int> second = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        final Future<MutationResult<int>> secondRun = mutation.run(
          () => second.future,
        );

        first.complete(1);
        await firstRun;
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(mutation.isLoading, isTrue);

        second.complete(2);
        expect(await secondRun, isA<MutationSucceeded<int>>());

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
      });

      test('keeps a reset mutation until its old execution ends', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> action = Completer<int>();

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        mutation.reset();
        await flushMicrotasks();

        expect(group('key'), same(mutation));

        action.complete(1);
        await run;
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('disposes a kept success once it is reset', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.success},
        );
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);
        await flushMicrotasks();
        expect(mutation.isDisposed, isFalse);

        mutation.reset();
        expect(mutation.isDisposed, isFalse);

        await flushMicrotasks();
        expect(mutation.isDisposed, isTrue);
        expect(group('key'), isNot(same(mutation)));
      });

      test('disposes the mutation once for several changes', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        mutation.subscribe((_) {}).cancel();
        mutation.subscribe((_) {}).cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('ignores a pending check after the group is disposed', () async {
        final MutationGroup<int> group = MutationGroup<int>();
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);
        group.dispose();

        expect(mutation.isDisposed, isTrue);
        await expectLater(flushMicrotasks(), completes);
      });
    });

    group('keepAliveStates', () {
      test('keeps a success alive', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.success},
        );
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(group('key'), same(mutation));
        expect(group('key').data, 42);
      });

      test('keeps an error alive', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.error},
        );
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => throw const TestError('Failed.'));
        await flushMicrotasks();

        expect(mutation.isDisposed, isFalse);
        expect(group('key'), same(mutation));
      });

      test('keeping success does not keep an error', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.success},
        );
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => throw const TestError('Failed.'));
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeping error does not keep a success', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{KeepAliveState.error},
        );
        final Mutation<int> mutation = group('key');

        await mutation.run(() async => 42);
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });

      test('keeps both states alive', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{
            KeepAliveState.success,
            KeepAliveState.error,
          },
        );
        final Mutation<int> success = group('success');
        final Mutation<int> error = group('error');

        await success.run(() async => 42);
        await error.run(() async => throw const TestError('Failed.'));
        await flushMicrotasks();

        expect(group('success'), same(success));
        expect(group('error'), same(error));
      });

      test('never keeps an idle mutation', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{
            KeepAliveState.success,
            KeepAliveState.error,
          },
        );
        final Mutation<int> mutation = group('key');

        mutation.subscribe((_) {}).cancel();
        await flushMicrotasks();

        expect(mutation.isDisposed, isTrue);
      });
    });

    group('dispose with a key', () {
      test('does nothing for an unknown key', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');

        group.dispose('missing');

        expect(mutation.isDisposed, isFalse);
      });

      test('disposes a subscribed mutation', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final StateSubscription subscription = mutation.subscribe((_) {});

        group.dispose('key');

        expect(mutation.isDisposed, isTrue);
        expect(subscription.cancel, returnsNormally);
      });

      test('disposes a kept success or error', () async {
        final MutationGroup<int> group = createGroup<int>(
          keepAliveStates: <KeepAliveState>{
            KeepAliveState.success,
            KeepAliveState.error,
          },
        );
        final Mutation<int> success = group('success');
        final Mutation<int> error = group('error');
        await success.run(() async => 42);
        await error.run(() async => throw const TestError('Failed.'));

        group
          ..dispose('success')
          ..dispose('error');

        expect(success.isDisposed, isTrue);
        expect(error.isDisposed, isTrue);
      });

      test('ignores the active execution of a loading mutation', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> action = Completer<int>();

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        group.dispose('key');

        expect(mutation.isDisposed, isTrue);

        action.complete(42);
        expectIgnored(await run, MutationIgnoreReason.disposed);
      });

      test('leaves the other keys untouched', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group('one');
        final Mutation<int> second = group('two');

        group.dispose('one');

        expect(first.isDisposed, isTrue);
        expect(second.isDisposed, isFalse);
        expect(group('two'), same(second));
      });

      test('gives the key a new mutation afterwards', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group('key');

        group.dispose('key');
        final Mutation<int> second = group('key');

        expect(second, isNot(same(first)));
        expect(await second.run(() async => 42), isA<MutationSucceeded<int>>());
        expect(second.data, 42);
      });
    });

    group('dispose without a key', () {
      test('disposes every mutation', () {
        final MutationGroup<int> group = createGroup<int>();
        final List<Mutation<int>> mutations = <Mutation<int>>[
          group('one'),
          group('two'),
          group('three'),
        ];
        for (final Mutation<int> mutation in mutations) {
          mutation.subscribe((_) {});
        }

        group.dispose();

        for (final Mutation<int> mutation in mutations) {
          expect(mutation.isDisposed, isTrue);
        }
      });

      test('ignores the active executions', () async {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> mutation = group('key');
        final Completer<int> action = Completer<int>();

        final Future<MutationResult<int>> run = mutation.run(
          () => action.future,
        );
        group.dispose();
        action.complete(100);

        expectIgnored(await run, MutationIgnoreReason.disposed);
      });

      test('keeps the group usable', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group('key');

        group.dispose();

        expect(group('key'), isNot(same(first)));
      });

      test('can be called on an empty group, more than once', () {
        final MutationGroup<int> group = MutationGroup<int>();

        expect(group.dispose, returnsNormally);
        expect(group.dispose, returnsNormally);
      });
    });

    group('a mutation disposed directly', () {
      test('is forgotten by the group', () {
        final MutationGroup<int> group = createGroup<int>();
        final Mutation<int> first = group('key');

        first.dispose();
        final Mutation<int> second = group('key');

        expect(second, isNot(same(first)));
        expect(second.isDisposed, isFalse);
      });

      test(
        'does not affect the newer mutation of its key when disposed again',
        () {
          final MutationGroup<int> group = createGroup<int>();
          final Mutation<int> first = group('key');
          group.dispose('key');
          final Mutation<int> second = group('key');

          first.dispose();

          expect(group('key'), same(second));
        },
      );
    });

    group('mutations', () {
      test('keep their policy and results per key', () async {
        final MutationGroup<int> group = createGroup<int>(
          concurrency: MutationConcurrency.latestOnly,
        );
        final Mutation<int> mutation = group('key');
        final Completer<int> first = Completer<int>();

        final Future<MutationResult<int>> firstRun = mutation.run(
          () => first.future,
        );
        expect(
          await group('other').run(() async => 3),
          isA<MutationSucceeded<int>>(),
        );
        expect(
          await mutation.run(() async => 2),
          isA<MutationSucceeded<int>>(),
        );

        first.complete(1);
        expectIgnored(await firstRun, MutationIgnoreReason.replaced);
        expect(mutation.data, 2);
      });
    });
  });
}
