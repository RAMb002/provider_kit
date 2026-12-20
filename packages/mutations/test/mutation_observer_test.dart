import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/recording_observer.dart';
import 'support/test_error.dart';

void main() {
  group('Mutation reports to the configured observer', () {
    test('its creation', () {
      final RecordingObserver observer = RecordingObserver().install();

      final Mutation<int> mutation = createMutation<int>();

      expect(observer.created, <Object>[same(mutation)]);
    });

    test('each state change of a successful execution', () async {
      final RecordingObserver observer = RecordingObserver().install();
      final Mutation<int> mutation = createMutation<int>();

      await mutation.run(() async => 42);

      expect(observer.changes, <Matcher>[
        isA<StateChange<Object?>>()
            .having(
              (StateChange<Object?> change) => change.previous,
              'previous',
              isA<MutationIdle<int>>(),
            )
            .having(
              (StateChange<Object?> change) => change.next,
              'next',
              isA<MutationLoading<int>>(),
            ),
        isA<StateChange<Object?>>()
            .having(
              (StateChange<Object?> change) => change.previous,
              'previous',
              isA<MutationLoading<int>>(),
            )
            .having(
              (StateChange<Object?> change) => change.next,
              'next',
              isA<MutationSuccess<int>>(),
            ),
      ]);
      expect(observer.errors, isEmpty);
    });

    test('a change before it is applied', () async {
      final List<MutationState<int>> statesDuringChange =
          <MutationState<int>>[];
      late final Mutation<int> mutation;
      RecordingObserver(
        onChanged: (_, _) => statesDuringChange.add(mutation.state),
      ).install();
      mutation = createMutation<int>();

      await mutation.run(() async => 1);

      expect(statesDuringChange, <Matcher>[
        isA<MutationIdle<int>>(),
        isA<MutationLoading<int>>(),
      ]);
    });

    test('a failed execution, after its error state', () async {
      final List<String> events = <String>[];
      final RecordingObserver observer = RecordingObserver(
        onChanged: (_, StateChange<Object?> change) =>
            events.add('change to ${change.next.runtimeType}'),
      ).install();
      final Mutation<int> mutation = createMutation<int>();
      const TestError error = TestError('Failed.');

      await mutation.run(
        () async => throw error,
        onError: (_, _) => events.add('onError'),
      );

      expect(observer.errors, <Object>[error]);
      expect(events, <String>[
        'change to MutationLoading<int>',
        'change to MutationError<int>',
        'onError',
      ]);
    });

    test('its disposal, once', () {
      final RecordingObserver observer = RecordingObserver().install();
      final Mutation<int> mutation = Mutation<int>();

      mutation
        ..dispose()
        ..dispose();

      expect(observer.disposed, <Object>[same(mutation)]);
    });

    test('the lifecycle of a group mutation, up to its automatic '
        'disposal', () async {
      final RecordingObserver observer = RecordingObserver().install();
      final MutationGroup<int> group = createGroup<int>();
      final Mutation<int> mutation = group('key');

      await mutation.run(() async => throw const TestError('Failed.'));
      await flushMicrotasks();

      expect(observer.created, <Object>[same(mutation)]);
      expect(
        observer.changes
            .map((StateChange<Object?> change) => change.next)
            .toList(),
        <Matcher>[isA<MutationLoading<int>>(), isA<MutationError<int>>()],
      );
      expect(observer.errors, <Object>[const TestError('Failed.')]);
      expect(mutation.isDisposed, isTrue);
      expect(observer.disposed, <Object>[same(mutation)]);
    });

    test('nothing for changes that are skipped', () async {
      final RecordingObserver observer = RecordingObserver().install();
      final Mutation<int> mutation = createMutation<int>(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );
      final Completer<int> active = Completer<int>();

      mutation.reset();
      final Future<MutationResult<int>> activeRun = mutation.run(
        () => active.future,
      );
      await mutation.run(() async => 2);

      expect(observer.changes, hasLength(1));

      active.complete(1);
      await activeRun;
    });

    test('nothing when no observer is set', () async {
      final Mutation<int> mutation = createMutation<int>();

      expect(await mutation.run(() async => 1), isA<MutationSucceeded<int>>());
    });

    test(
      'a failing observer to the zone without breaking the mutation',
      () async {
        final List<Object> reported = <Object>[];
        _ThrowingObserver().install();

        await runZonedGuarded(() async {
          final Mutation<int> mutation = Mutation<int>();
          await mutation.run(() async => throw const TestError('Failed.'));
          mutation.dispose();
        }, (Object error, _) => reported.add(error));

        expect(reported, <Object>[
          _ThrowingObserver.error, // onCreate
          _ThrowingObserver.error, // onChange to loading
          _ThrowingObserver.error, // onChange to error
          _ThrowingObserver.error, // onError
          _ThrowingObserver.error, // onDispose
        ]);
      },
    );

    test('a failing observer still lets the state change', () async {
      final List<MutationState<int>> states = <MutationState<int>>[];
      _ThrowingObserver().install();

      final MutationResult<int>? result =
          await runZonedGuarded<Future<MutationResult<int>>>(() async {
            final Mutation<int> mutation = Mutation<int>();
            mutation.subscribe(states.add);
            final MutationResult<int> result = await mutation.run(
              () async => 42,
            );
            mutation.dispose();
            return result;
          }, (_, _) {});

      expect(result, isA<MutationSucceeded<int>>());
      expect(states, <Matcher>[
        isA<MutationLoading<int>>(),
        isA<MutationSuccess<int>>(),
      ]);
    });

    group('when the observer acts on the mutation', () {
      test('a reset during the loading change keeps it idle', () async {
        late final Mutation<int> mutation;
        bool actionStarted = false;
        RecordingObserver(
          onChanged: (_, StateChange<Object?> change) {
            if (change.next is MutationLoading<int>) mutation.reset();
          },
        ).install();
        mutation = createMutation<int>();

        final MutationResult<int> result = await mutation.run(() async {
          actionStarted = true;
          return 42;
        });

        expectIgnored(result, MutationIgnoreReason.reset);
        expect(actionStarted, isFalse);
        expect(mutation.state, isA<MutationIdle<int>>());
      });

      test(
        'a disposal during the loading change ignores the execution',
        () async {
          late final Mutation<int> mutation;
          bool actionStarted = false;
          int successCalls = 0;
          RecordingObserver(
            onChanged: (_, StateChange<Object?> change) {
              if (change.next is MutationLoading<int>) mutation.dispose();
            },
          ).install();
          mutation = Mutation<int>();

          final MutationResult<int> result = await mutation.run(() async {
            actionStarted = true;
            return 42;
          }, onSuccess: (_) => successCalls++);

          expectIgnored(result, MutationIgnoreReason.disposed);
          expect(actionStarted, isFalse);
          expect(successCalls, 0);
          expect(mutation.isDisposed, isTrue);
          expect(mutation.state, isA<MutationIdle<int>>());
        },
      );

      test('a reset during the success change wins over the success', () async {
        late final Mutation<int> mutation;
        int successCalls = 0;
        RecordingObserver(
          onChanged: (_, StateChange<Object?> change) {
            if (change.next is MutationSuccess<int>) mutation.reset();
          },
        ).install();
        mutation = createMutation<int>();
        final List<MutationState<int>> states = recordStates(mutation);

        final MutationResult<int> result = await mutation.run(
          () async => 42,
          onSuccess: (_) => successCalls++,
        );

        // The outcome was committed, so the execution still succeeds.
        expect(result, isA<MutationSucceeded<int>>());
        expect(successCalls, 1);
        expect(states, <Matcher>[
          isA<MutationLoading<int>>(),
          isA<MutationIdle<int>>(),
        ]);
      });
    });
  });
}

/// An observer whose every method throws [error].
final class _ThrowingObserver extends StateObserver {
  static final StateError error = StateError('Observer failed.');

  void install() {
    configureMutations(observer: this);
    addTearDown(resetMutationsForTesting);
  }

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    throw error;
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    throw error;
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    throw _ThrowingObserver.error;
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    throw error;
  }
}
