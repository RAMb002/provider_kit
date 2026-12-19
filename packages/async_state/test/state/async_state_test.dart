import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

void main() {
  final error = StateError('Request failed.');
  final stackTrace = StackTrace.current;
  void retry() {}

  const initial = AsyncInitial<int>();
  const loading = AsyncLoading<int>('Loading items.', 0.5);
  const data = AsyncData<int>(42);
  final failure = AsyncError<int>(error, stackTrace, onRetry: retry);

  final states = <AsyncState<int>>[initial, loading, data, failure];

  group('AsyncInitial', () {
    test('instances of the same type are equal', () {
      expect(const AsyncInitial<int>(), const AsyncInitial<int>());
      expect(
        const AsyncInitial<int>().hashCode,
        const AsyncInitial<int>().hashCode,
      );
    });

    test('toString names the state', () {
      expect(initial.toString(), 'AsyncInitial');
    });
  });

  group('AsyncLoading', () {
    group('construction', () {
      test('stores message and progress', () {
        expect(loading.message, 'Loading items.');
        expect(loading.progress, 0.5);
      });

      test('message and progress default to null', () {
        const state = AsyncLoading<int>();

        expect(state.message, isNull);
        expect(state.progress, isNull);
      });
    });

    group('equality', () {
      test('instances with equal values are equal', () {
        const first = AsyncLoading<int>('Loading.', 0.5);
        const second = AsyncLoading<int>('Loading.', 0.5);

        expect(first, second);
        expect(first.hashCode, second.hashCode);
      });

      test('instances with different messages are not equal', () {
        expect(
          const AsyncLoading<int>('First.'),
          isNot(const AsyncLoading<int>('Second.')),
        );
      });

      test('instances with different progress are not equal', () {
        expect(
          const AsyncLoading<int>(null, 0.25),
          isNot(const AsyncLoading<int>(null, 0.75)),
        );
      });
    });

    test('toString includes message and progress', () {
      expect(
        loading.toString(),
        'AsyncLoading { message: Loading items., progress: 0.5 }',
      );
    });
  });

  group('AsyncData', () {
    group('construction', () {
      test('stores the data', () {
        expect(data.data, 42);
      });

      test('represents an empty collection as data', () {
        const state = AsyncData<List<int>>([]);

        expect(state.isData, isTrue);
        expect(state.data, isEmpty);
      });

      test('represents null as data for nullable types', () {
        const state = AsyncData<int?>(null);

        expect(state.isData, isTrue);
        expect(state.data, isNull);
      });
    });

    group('equality', () {
      test('instances with equal data are equal', () {
        expect(const AsyncData<int>(1), const AsyncData<int>(1));
        expect(
          const AsyncData<int>(1).hashCode,
          const AsyncData<int>(1).hashCode,
        );
      });

      test('instances with different data are not equal', () {
        expect(const AsyncData<int>(1), isNot(const AsyncData<int>(2)));
      });

      test('uses the equality of the data', () {
        final items = [1, 2];

        expect(AsyncData<List<int>>(items), AsyncData<List<int>>(items));
        expect(
          AsyncData<List<int>>([1, 2]),
          isNot(AsyncData<List<int>>(items)),
        );
      });
    });

    test('toString includes the data', () {
      expect(data.toString(), 'AsyncData { data: 42 }');
    });
  });

  group('AsyncError', () {
    group('construction', () {
      test('stores the original error and stack trace', () {
        final state = AsyncError<int>(error, stackTrace);

        expect(state.error, same(error));
        expect(state.stackTrace, same(stackTrace));
      });

      test('generates error information when none is provided', () {
        final state = AsyncError<int>(error, stackTrace);

        expect(state.errorInfo, ErrorInfo(message: error.toString()));
      });

      test('uses explicitly provided error information', () {
        const info = ErrorInfo(message: 'Mapped.', code: 'mapped');

        final state = AsyncError<int>(error, stackTrace, errorInfo: info);

        expect(state.errorInfo, same(info));
      });

      test('onRetry defaults to null', () {
        expect(AsyncError<int>(error, stackTrace).onRetry, isNull);
      });

      test('stores the retry callback', () {
        expect(failure.onRetry, same(retry));
      });

      test('message returns the error information message', () {
        const info = ErrorInfo(message: 'Mapped.');

        final state = AsyncError<int>(error, stackTrace, errorInfo: info);

        expect(state.message, 'Mapped.');
      });
    });

    group('equality', () {
      test('instances with equal fields are equal', () {
        final first = AsyncError<int>(error, stackTrace, onRetry: retry);
        final second = AsyncError<int>(error, stackTrace, onRetry: retry);

        expect(first, second);
        expect(first.hashCode, second.hashCode);
      });

      test('instances with different errors are not equal', () {
        expect(
          AsyncError<int>(error, stackTrace),
          isNot(AsyncError<int>(StateError('Other.'), stackTrace)),
        );
      });

      test('instances with different stack traces are not equal', () {
        expect(
          AsyncError<int>(error, stackTrace),
          isNot(AsyncError<int>(error, StackTrace.empty)),
        );
      });

      test('instances with different error information are not equal', () {
        expect(
          AsyncError<int>(error, stackTrace),
          isNot(
            AsyncError<int>(
              error,
              stackTrace,
              errorInfo: const ErrorInfo(message: 'Other.'),
            ),
          ),
        );
      });

      test('instances with different retry callbacks are not equal', () {
        expect(
          AsyncError<int>(error, stackTrace, onRetry: retry),
          isNot(AsyncError<int>(error, stackTrace)),
        );
      });
    });

    group('toString', () {
      test('includes the error details', () {
        const info = ErrorInfo(message: 'Mapped.', code: 'mapped');

        final state = AsyncError<int>(
          error,
          StackTrace.empty,
          errorInfo: info,
          onRetry: retry,
        );

        expect(
          state.toString(),
          'AsyncError { errorInfo: $info, error: $error, '
          'stackTrace: ${StackTrace.empty}, onRetry: true }',
        );
      });

      test('reports a missing retry callback', () {
        expect(
          AsyncError<int>(error, stackTrace).toString(),
          contains('onRetry: false'),
        );
      });
    });
  });

  group('AsyncState', () {
    group('equality across variants', () {
      test('states of different variants are not equal', () {
        for (final first in states) {
          for (final second in states) {
            if (identical(first, second)) continue;

            expect(first, isNot(second));
          }
        }
      });

      test('states with different type arguments are not equal', () {
        expect(const AsyncInitial<int>(), isNot(const AsyncInitial<String>()));
        expect(const AsyncLoading<int>(), isNot(const AsyncLoading<String>()));
        expect(const AsyncData<Object?>(1), isNot(const AsyncData<int>(1)));
        expect(
          AsyncError<int>(error, stackTrace),
          isNot(AsyncError<String>(error, stackTrace)),
        );
      });
    });

    group('exhaustive switch', () {
      test('matches each variant and destructures its fields', () {
        String describe(AsyncState<int> state) => switch (state) {
          AsyncInitial() => 'initial',
          AsyncLoading(:final message) => 'loading $message',
          AsyncData(:final data) => 'data $data',
          AsyncError(:final errorInfo) => 'error ${errorInfo.message}',
        };

        expect(states.map(describe), [
          'initial',
          'loading Loading items.',
          'data 42',
          'error $error',
        ]);
      });
    });

    group('when', () {
      String describe(AsyncState<int> state) => state.when(
        initialState: () => 'initial',
        loadingState: (message, progress) => 'loading $message $progress',
        dataState: (data) => 'data $data',
        errorState: (errorInfo, error, stackTrace, onRetry) => 'error',
      );

      test('invokes the callback of each state', () {
        expect(states.map(describe), [
          'initial',
          'loading Loading items. 0.5',
          'data 42',
          'error',
        ]);
      });

      test('passes every AsyncError value', () {
        late List<Object?> received;

        failure.when(
          initialState: () => fail('Unexpected initial state.'),
          loadingState: (_, _) => fail('Unexpected loading state.'),
          dataState: (_) => fail('Unexpected data state.'),
          errorState: (errorInfo, error, stackTrace, onRetry) {
            received = [errorInfo, error, stackTrace, onRetry];
          },
        );

        expect(received, [
          failure.errorInfo,
          same(error),
          same(stackTrace),
          same(retry),
        ]);
      });

      test('passes null loading values as provided', () {
        final result = const AsyncLoading<int>().when(
          initialState: () => 'initial',
          loadingState: (message, progress) => '$message $progress',
          dataState: (_) => 'data',
          errorState: (_, _, _, _) => 'error',
        );

        expect(result, 'null null');
      });
    });

    group('maybeWhen', () {
      test('invokes the matching callback when provided', () {
        final results = states.map(
          (state) => state.maybeWhen(
            initialState: () => 'initial',
            loadingState: (message, progress) => 'loading $progress',
            dataState: (data) => 'data $data',
            errorState: (errorInfo, error, stackTrace, onRetry) =>
                'error ${identical(onRetry, retry)}',
            orElse: () => 'else',
          ),
        );

        expect(results, ['initial', 'loading 0.5', 'data 42', 'error true']);
      });

      test('invokes orElse for every state without a callback', () {
        final results = states.map(
          (state) => state.maybeWhen(orElse: () => 'else'),
        );

        expect(results, ['else', 'else', 'else', 'else']);
      });

      test('invokes orElse only for states without a callback', () {
        final results = states.map(
          (state) => state.maybeWhen(
            errorState: (errorInfo, error, stackTrace, onRetry) => 'error',
            orElse: () => 'else',
          ),
        );

        expect(results, ['else', 'else', 'else', 'error']);
      });

      test('returns a null result from a matching callback', () {
        final result = data.maybeWhen<String?>(
          dataState: (_) => null,
          orElse: () => 'else',
        );

        expect(result, isNull);
      });
    });

    group('whenOrNull', () {
      test('invokes the matching callback when provided', () {
        final results = states.map(
          (state) => state.whenOrNull(
            initialState: () => 'initial',
            loadingState: (message, progress) => 'loading $message',
            dataState: (data) => 'data $data',
            errorState: (errorInfo, error, stackTrace, onRetry) =>
                'error ${errorInfo.message}',
          ),
        );

        expect(results, [
          'initial',
          'loading Loading items.',
          'data 42',
          'error $error',
        ]);
      });

      test('returns null for every state without a callback', () {
        expect(states.map((state) => state.whenOrNull<String>()), [
          null,
          null,
          null,
          null,
        ]);
      });
    });

    group('map', () {
      test('passes each complete state to its mapper', () {
        final results = states.map(
          (state) => state.map<AsyncState<int>>(
            initialState: (state) => state,
            loadingState: (state) => state,
            dataState: (state) => state,
            errorState: (state) => state,
          ),
        );

        expect(results, [
          same(initial),
          same(loading),
          same(data),
          same(failure),
        ]);
      });
    });

    group('maybeMap', () {
      test('passes the complete state to the matching mapper', () {
        final results = states.map(
          (state) => state.maybeMap<AsyncState<int>?>(
            initialState: (state) => state,
            loadingState: (state) => state,
            dataState: (state) => state,
            errorState: (state) => state,
            orElse: () => null,
          ),
        );

        expect(results, [
          same(initial),
          same(loading),
          same(data),
          same(failure),
        ]);
      });

      test('invokes orElse for every state without a mapper', () {
        final results = states.map(
          (state) => state.maybeMap(orElse: () => 'else'),
        );

        expect(results, ['else', 'else', 'else', 'else']);
      });

      test('invokes orElse only for states without a mapper', () {
        final results = states.map(
          (state) => state.maybeMap(
            dataState: (state) => 'data ${state.data}',
            orElse: () => 'else',
          ),
        );

        expect(results, ['else', 'else', 'data 42', 'else']);
      });
    });

    group('mapOrNull', () {
      test('passes the complete state to the matching mapper', () {
        final results = states.map(
          (state) => state.mapOrNull<AsyncState<int>>(
            initialState: (state) => state,
            loadingState: (state) => state,
            dataState: (state) => state,
            errorState: (state) => state,
          ),
        );

        expect(results, [
          same(initial),
          same(loading),
          same(data),
          same(failure),
        ]);
      });

      test('returns null for every state without a mapper', () {
        expect(states.map((state) => state.mapOrNull<String>()), [
          null,
          null,
          null,
          null,
        ]);
      });
    });

    group('type getters', () {
      test('match exactly one variant', () {
        List<bool> flags(AsyncState<int> state) => [
          state.isInitial,
          state.isLoading,
          state.isData,
          state.isError,
        ];

        expect(states.map(flags), [
          [true, false, false, false],
          [false, true, false, false],
          [false, false, true, false],
          [false, false, false, true],
        ]);
      });
    });

    group('dataOrNull', () {
      test('returns the data of AsyncData', () {
        expect(data.dataOrNull, 42);
      });

      test('returns null for states without data', () {
        expect([initial, loading, failure].map((state) => state.dataOrNull), [
          null,
          null,
          null,
        ]);
      });
    });

    group('data', () {
      test('returns the data of AsyncData', () {
        final AsyncState<int> state = data;

        expect(state.data, 42);
      });

      test('throws a StateError naming the current state otherwise', () {
        for (final state in [initial, loading, failure]) {
          expect(
            () => state.data,
            throwsA(
              isA<StateError>().having(
                (error) => error.message,
                'message',
                contains('Current state: ${state.runtimeType}.'),
              ),
            ),
          );
        }
      });
    });
  });
}
