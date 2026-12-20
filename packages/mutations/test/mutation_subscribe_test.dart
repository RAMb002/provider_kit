import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';

void main() {
  group('Mutation.subscribe', () {
    test('does not deliver the current state', () {
      final Mutation<int> mutation = createMutation<int>();

      expect(recordStates(mutation), isEmpty);
    });

    test('delivers each new state to every subscriber', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<MutationState<int>> first = recordStates(mutation);
      final List<MutationState<int>> second = recordStates(mutation);

      await mutation.run(() async => 1);

      final List<Matcher> expected = <Matcher>[
        isA<MutationLoading<int>>(),
        isA<MutationSuccess<int>>(),
      ];
      expect(first, expected);
      expect(second, expected);
    });

    test('calls subscribers in subscription order', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<String> calls = <String>[];
      final StateSubscription first = mutation.subscribe((_) => calls.add('a'));
      final StateSubscription second = mutation.subscribe(
        (_) => calls.add('b'),
      );
      addTearDown(first.cancel);
      addTearDown(second.cancel);

      await mutation.run(() async => 1);

      expect(calls, <String>['a', 'b', 'a', 'b']);
    });

    test('delivers the state that was just applied', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<bool> matches = <bool>[];
      final StateSubscription subscription = mutation.subscribe(
        (MutationState<int> state) =>
            matches.add(identical(state, mutation.state)),
      );
      addTearDown(subscription.cancel);

      await mutation.run(() async => 1);

      expect(matches, <bool>[true, true]);
    });

    test('stops delivering after cancel', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<MutationState<int>> states = <MutationState<int>>[];
      final StateSubscription subscription = mutation.subscribe(states.add);

      await mutation.run(() async => 1);
      subscription.cancel();
      await mutation.run(() async => 2);

      expect(states, hasLength(2));
    });

    test('cancel can be called more than once', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<MutationState<int>> other = recordStates(mutation);
      final StateSubscription subscription = mutation.subscribe((_) {});

      subscription
        ..cancel()
        ..cancel();
      await mutation.run(() async => 1);

      expect(other, hasLength(2));
    });

    test('treats each subscription of a listener independently', () async {
      final Mutation<int> mutation = createMutation<int>();
      final List<MutationState<int>> states = <MutationState<int>>[];
      final StateSubscription first = mutation.subscribe(states.add);
      final StateSubscription second = mutation.subscribe(states.add);
      addTearDown(second.cancel);

      await mutation.run(() async => 1);
      expect(states, hasLength(4));

      first.cancel();
      mutation.reset();

      expect(states, hasLength(5));
    });

    test('a subscription cancelled during a notification is not called', () {
      final Mutation<int> mutation = createMutation<int>();
      final List<MutationState<int>> states = <MutationState<int>>[];
      late final StateSubscription second;
      final StateSubscription first = mutation.subscribe(
        (_) => second.cancel(),
      );
      second = mutation.subscribe(states.add);
      addTearDown(first.cancel);

      unawaited(mutation.run(() => Completer<int>().future));

      expect(states, isEmpty);
    });

    test(
      'a subscriber added during a notification starts at the next one',
      () async {
        final Mutation<int> mutation = createMutation<int>();
        final List<MutationState<int>> states = <MutationState<int>>[];
        StateSubscription? added;
        final StateSubscription subscription = mutation.subscribe((_) {
          added ??= mutation.subscribe(states.add);
        });
        addTearDown(subscription.cancel);
        addTearDown(() => added?.cancel());

        await mutation.run(() async => 1);

        expect(states, <Matcher>[isA<MutationSuccess<int>>()]);
      },
    );

    test('reports a throwing subscriber and keeps notifying', () async {
      final Mutation<int> mutation = createMutation<int>();
      final StateError error = StateError('Subscriber failed.');
      final List<Object> reported = <Object>[];
      final StateSubscription failing = mutation.subscribe((_) => throw error);
      final List<MutationState<int>> states = recordStates(mutation);
      addTearDown(failing.cancel);

      final MutationResult<int>? result =
          await runZonedGuarded<Future<MutationResult<int>>>(
            () => mutation.run(() async => 1),
            (Object error, _) => reported.add(error),
          );

      expect(result, isA<MutationSucceeded<int>>());
      expect(reported, <Object>[error, error]);
      expect(states, hasLength(2));
      expect(mutation.data, 1);
    });

    test('delivers the latest state when a subscriber changes it', () async {
      final Mutation<int> mutation = createMutation<int>();
      final StateSubscription resetting = mutation.subscribe((
        MutationState<int> state,
      ) {
        if (state.isSuccess) mutation.reset();
      });
      final List<MutationState<int>> states = recordStates(mutation);
      addTearDown(resetting.cancel);

      await mutation.run(() async => 1);

      // The reset is delivered first, then the rest of the success
      // notification delivers the current state.
      expect(states, <Matcher>[
        isA<MutationLoading<int>>(),
        isA<MutationIdle<int>>(),
        isA<MutationIdle<int>>(),
      ]);
      expect(mutation.isIdle, isTrue);
    });

    test('cancel is safe after the mutation is disposed', () {
      final Mutation<int> mutation = Mutation<int>();
      final StateSubscription subscription = mutation.subscribe((_) {});

      mutation.dispose();

      expect(subscription.cancel, returnsNormally);
    });
  });
}
