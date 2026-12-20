import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/test_error.dart';

void main() {
  const TestError error = TestError('Failed.');
  final StackTrace stackTrace = StackTrace.current;

  late final MutationState<int> idle;
  late final MutationState<int> loading;
  late final MutationState<int> success;
  late final MutationState<int> failure;

  setUpAll(() async {
    idle = idleState<int>();
    loading = loadingState<int>();
    success = await successState<int>(42);
    failure = await errorState<int>(error, stackTrace);
  });

  List<MutationState<int>> allStates() => <MutationState<int>>[
    idle,
    loading,
    success,
    failure,
  ];

  group('MutationState', () {
    test('error states keep the error, its stack trace and info', () {
      final MutationError<int> state = failure as MutationError<int>;

      expect(state.error, same(error));
      expect(state.stackTrace, same(stackTrace));
      expect(state.errorInfo, ErrorInfo(message: error.toString()));
      expect(state.message, error.toString());
    });

    test('success states keep nullable data', () async {
      final MutationState<int?> state = await successState<int?>(null);

      expect((state as MutationSuccess<int?>).data, isNull);
    });

    group('when', () {
      test('calls the callback of each state with its values', () {
        Object? receivedError;
        StackTrace? receivedStackTrace;

        final List<String> results = <String>[
          for (final MutationState<int> state in allStates())
            state.when(
              idle: () => 'idle',
              loading: () => 'loading',
              success: (int data) => 'success $data',
              error:
                  (ErrorInfo errorInfo, Object error, StackTrace stackTrace) {
                    receivedError = error;
                    receivedStackTrace = stackTrace;
                    return 'error ${errorInfo.message}';
                  },
            ),
        ];

        expect(results, <String>[
          'idle',
          'loading',
          'success 42',
          'error $error',
        ]);
        expect(receivedError, same(error));
        expect(receivedStackTrace, same(stackTrace));
      });
    });

    group('maybeWhen', () {
      test('calls the matching callback', () {
        expect(
          idle.maybeWhen(idle: () => 'idle', orElse: () => 'else'),
          'idle',
        );
        expect(
          loading.maybeWhen(loading: () => 'loading', orElse: () => 'else'),
          'loading',
        );
        expect(
          success.maybeWhen(
            success: (int data) => 'success $data',
            orElse: () => 'else',
          ),
          'success 42',
        );
        expect(
          failure.maybeWhen(
            error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
                <Object>[errorInfo, error, stackTrace],
            orElse: () => <Object>[],
          ),
          <Object>[ErrorInfo(message: error.toString()), error, stackTrace],
        );
      });

      test('calls orElse when the matching callback is missing', () {
        for (final MutationState<int> state in allStates()) {
          expect(state.maybeWhen(orElse: () => 'else'), 'else');
        }
      });
    });

    group('whenOrNull', () {
      test('calls the matching callback', () {
        expect(idle.whenOrNull(idle: () => 'idle'), 'idle');
        expect(loading.whenOrNull(loading: () => 'loading'), 'loading');
        expect(success.whenOrNull(success: (int data) => data), 42);
        expect(
          failure.whenOrNull(
            error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
                <Object>[errorInfo, error, stackTrace],
          ),
          <Object>[ErrorInfo(message: error.toString()), error, stackTrace],
        );
      });

      test('returns null when the matching callback is missing', () {
        for (final MutationState<int> state in allStates()) {
          expect(state.whenOrNull<String>(), isNull);
        }
      });
    });

    group('map', () {
      test('calls the callback of each state with the state', () {
        final List<MutationState<int>> received = <MutationState<int>>[
          for (final MutationState<int> state in allStates())
            state.map<MutationState<int>>(
              idle: (MutationIdle<int> idle) => idle,
              loading: (MutationLoading<int> loading) => loading,
              success: (MutationSuccess<int> success) => success,
              error: (MutationError<int> error) => error,
            ),
        ];

        expect(received, <Matcher>[
          same(idle),
          same(loading),
          same(success),
          same(failure),
        ]);
      });
    });

    group('maybeMap', () {
      test('calls the matching callback with the state', () {
        Object? orElse() => null;

        expect(
          idle.maybeMap(idle: (MutationIdle<int> idle) => idle, orElse: orElse),
          same(idle),
        );
        expect(
          loading.maybeMap(
            loading: (MutationLoading<int> loading) => loading,
            orElse: orElse,
          ),
          same(loading),
        );
        expect(
          success.maybeMap(
            success: (MutationSuccess<int> success) => success,
            orElse: orElse,
          ),
          same(success),
        );
        expect(
          failure.maybeMap(
            error: (MutationError<int> error) => error,
            orElse: orElse,
          ),
          same(failure),
        );
      });

      test('calls orElse when the matching callback is missing', () {
        for (final MutationState<int> state in allStates()) {
          expect(state.maybeMap(orElse: () => 'else'), 'else');
        }
      });
    });

    group('mapOrNull', () {
      test('calls the matching callback with the state', () {
        expect(
          idle.mapOrNull(idle: (MutationIdle<int> idle) => idle),
          same(idle),
        );
        expect(
          loading.mapOrNull(loading: (MutationLoading<int> loading) => loading),
          same(loading),
        );
        expect(
          success.mapOrNull(success: (MutationSuccess<int> success) => success),
          same(success),
        );
        expect(
          failure.mapOrNull(error: (MutationError<int> error) => error),
          same(failure),
        );
      });

      test('returns null when the matching callback is missing', () {
        for (final MutationState<int> state in allStates()) {
          expect(state.mapOrNull<String>(), isNull);
        }
      });
    });

    test('flags match the state', () {
      expect(
        <List<bool>>[
          for (final MutationState<int> state in allStates())
            <bool>[
              state.isIdle,
              state.isLoading,
              state.isSuccess,
              state.isError,
            ],
        ],
        <List<bool>>[
          <bool>[true, false, false, false],
          <bool>[false, true, false, false],
          <bool>[false, false, true, false],
          <bool>[false, false, false, true],
        ],
      );
    });

    group('equality', () {
      test('idle and loading states are equal by type', () {
        expect(idleState<int>(), idle);
        expect(idleState<int>().hashCode, idle.hashCode);
        expect(loadingState<int>(), loading);
        expect(loadingState<int>().hashCode, loading.hashCode);
        expect(idle, isNot(loading));
      });

      test('success states are equal by data', () async {
        final MutationState<int> same42 = await successState<int>(42);

        expect(same42, success);
        expect(same42.hashCode, success.hashCode);
        expect(await successState<int>(7), isNot(success));
      });

      test('a success state is equal to itself when its data is NaN', () async {
        final MutationState<double> state = await successState<double>(
          double.nan,
        );

        expect(state, state);
      });

      test('error states are equal by error, stack trace and info', () async {
        final MutationState<int> equal = await errorState<int>(
          error,
          stackTrace,
        );

        expect(equal, failure);
        expect(equal.hashCode, failure.hashCode);
        expect(
          await errorState<int>(const TestError('Other.'), stackTrace),
          isNot(failure),
        );
        expect(
          await errorState<int>(error, StackTrace.current),
          isNot(failure),
        );
      });

      test('error states with different info are not equal', () async {
        configureMutations(
          errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
        );
        addTearDown(resetMutationsForTesting);

        expect(await errorState<int>(error, stackTrace), isNot(failure));
      });

      test('states of different types are not equal', () async {
        expect(idleState<String>(), isNot(idle));
        expect(loadingState<String>(), isNot(loading));
        expect(await successState<num>(42), isNot(success));
        expect(await errorState<String>(error, stackTrace), isNot(failure));
      });
    });

    test('toString describes the state', () {
      expect(idle.toString(), 'MutationIdle');
      expect(loading.toString(), 'MutationLoading');
      expect(success.toString(), 'MutationSuccess { data: 42 }');
      expect(
        failure.toString(),
        'MutationError { errorInfo: ${ErrorInfo(message: error.toString())}, '
        'error: $error, stackTrace: $stackTrace }',
      );
    });
  });
}
