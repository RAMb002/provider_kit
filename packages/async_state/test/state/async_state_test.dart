import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

void main() {
  final StateError error = StateError('Request failed.');
  final StackTrace stackTrace = StackTrace.current;
  void retry() {}

  const AsyncInitial<int> initial = AsyncInitial<int>();
  const AsyncLoading<int> loading = AsyncLoading<int>('Loading items.', 0.5);
  const AsyncData<int> data = AsyncData<int>(42);
  final AsyncError<int> failure = AsyncError<int>(
    error,
    stackTrace,
    onRetry: retry,
  );

  final List<AsyncState<int>> states = <AsyncState<int>>[
    initial,
    loading,
    data,
    failure,
  ];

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
        const AsyncLoading<int> state = AsyncLoading<int>();

        expect(state.message, isNull);
        expect(state.progress, isNull);
      });
    });

    group('equality', () {
      test('instances with equal values are equal', () {
        const AsyncLoading<int> first = AsyncLoading<int>('Loading.', 0.5);
        const AsyncLoading<int> second = AsyncLoading<int>('Loading.', 0.5);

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
        const AsyncData<List<int>> state = AsyncData<List<int>>([]);

        expect(state.isData, isTrue);
        expect(state.data, isEmpty);
      });

      test('represents null as data for nullable types', () {
        const AsyncData<int?> state = AsyncData<int?>(null);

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
        final List<int> items = [1, 2];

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
        final AsyncError<int> state = AsyncError<int>(error, stackTrace);

        expect(state.error, same(error));
        expect(state.stackTrace, same(stackTrace));
      });

      test('generates error information when none is provided', () {
        final AsyncError<int> state = AsyncError<int>(error, stackTrace);

        expect(state.errorInfo, ErrorInfo(message: error.toString()));
      });

      test('uses explicitly provided error information', () {
        const ErrorInfo info = ErrorInfo(message: 'Mapped.', code: 'mapped');

        final AsyncError<int> state = AsyncError<int>(
          error,
          stackTrace,
          errorInfo: info,
        );

        expect(state.errorInfo, same(info));
      });

      test('onRetry defaults to null', () {
        expect(AsyncError<int>(error, stackTrace).onRetry, isNull);
      });

      test('stores the retry callback', () {
        expect(failure.onRetry, same(retry));
      });

      test('message returns the error information message', () {
        const ErrorInfo info = ErrorInfo(message: 'Mapped.');

        final AsyncError<int> state = AsyncError<int>(
          error,
          stackTrace,
          errorInfo: info,
        );

        expect(state.message, 'Mapped.');
      });
    });

    group('equality', () {
      test('instances with equal fields are equal', () {
        final AsyncError<int> first = AsyncError<int>(
          error,
          stackTrace,
          onRetry: retry,
        );
        final AsyncError<int> second = AsyncError<int>(
          error,
          stackTrace,
          onRetry: retry,
        );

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
        const ErrorInfo info = ErrorInfo(message: 'Mapped.', code: 'mapped');

        final AsyncError<int> state = AsyncError<int>(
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
        for (final AsyncState<int> first in states) {
          for (final AsyncState<int> second in states) {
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
          AsyncLoading(:final String? message) => 'loading $message',
          AsyncData(:final int data) => 'data $data',
          AsyncError(:final ErrorInfo errorInfo) =>
            'error ${errorInfo.message}',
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
        loadingState: (String? message, double? progress) =>
            'loading $message $progress',
        dataState: (int data) => 'data $data',
        errorState: (
          ErrorInfo errorInfo,
          Object error,
          StackTrace stackTrace,
          RetryCallback? onRetry,
        ) => 'error',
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
          errorState:
              (
                ErrorInfo errorInfo,
                Object error,
                StackTrace stackTrace,
                RetryCallback? onRetry,
              ) {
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
        final String result = const AsyncLoading<int>().when(
          initialState: () => 'initial',
          loadingState: (String? message, double? progress) =>
              '$message $progress',
          dataState: (_) => 'data',
          errorState: (_, _, _, _) => 'error',
        );

        expect(result, 'null null');
      });
    });

    group('maybeWhen', () {
      test('invokes the matching callback when provided', () {
        final Iterable<String> results = states.map(
          (AsyncState<int> state) => state.maybeWhen(
            initialState: () => 'initial',
            loadingState: (String? message, double? progress) =>
                'loading $progress',
            dataState: (int data) => 'data $data',
            errorState: (
              ErrorInfo errorInfo,
              Object error,
              StackTrace stackTrace,
              RetryCallback? onRetry,
            ) => 'error ${identical(onRetry, retry)}',
            orElse: () => 'else',
          ),
        );

        expect(results, ['initial', 'loading 0.5', 'data 42', 'error true']);
      });

      test('invokes orElse for every state without a callback', () {
        final Iterable<String> results = states.map(
          (AsyncState<int> state) => state.maybeWhen(orElse: () => 'else'),
        );

        expect(results, ['else', 'else', 'else', 'else']);
      });

      test('invokes orElse only for states without a callback', () {
        final Iterable<String> results = states.map(
          (AsyncState<int> state) => state.maybeWhen(
            errorState: (
              ErrorInfo errorInfo,
              Object error,
              StackTrace stackTrace,
              RetryCallback? onRetry,
            ) => 'error',
            orElse: () => 'else',
          ),
        );

        expect(results, ['else', 'else', 'else', 'error']);
      });

      test('returns a null result from a matching callback', () {
        final String? result = data.maybeWhen<String?>(
          dataState: (_) => null,
          orElse: () => 'else',
        );

        expect(result, isNull);
      });
    });

    group('whenOrNull', () {
      test('invokes the matching callback when provided', () {
        final Iterable<String?> results = states.map(
          (AsyncState<int> state) => state.whenOrNull(
            initialState: () => 'initial',
            loadingState: (String? message, double? progress) =>
                'loading $message',
            dataState: (int data) => 'data $data',
            errorState: (
              ErrorInfo errorInfo,
              Object error,
              StackTrace stackTrace,
              RetryCallback? onRetry,
            ) => 'error ${errorInfo.message}',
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
        expect(
          states.map((AsyncState<int> state) => state.whenOrNull<String>()),
          [null, null, null, null],
        );
      });
    });

    group('map', () {
      test('passes each complete state to its mapper', () {
        final Iterable<AsyncState<int>> results = states.map(
          (AsyncState<int> state) => state.map<AsyncState<int>>(
            initialState: (AsyncInitial<int> state) => state,
            loadingState: (AsyncLoading<int> state) => state,
            dataState: (AsyncData<int> state) => state,
            errorState: (AsyncError<int> state) => state,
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
        final Iterable<AsyncState<int>?> results = states.map(
          (AsyncState<int> state) => state.maybeMap<AsyncState<int>?>(
            initialState: (AsyncInitial<int> state) => state,
            loadingState: (AsyncLoading<int> state) => state,
            dataState: (AsyncData<int> state) => state,
            errorState: (AsyncError<int> state) => state,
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
        final Iterable<String> results = states.map(
          (AsyncState<int> state) => state.maybeMap(orElse: () => 'else'),
        );

        expect(results, ['else', 'else', 'else', 'else']);
      });

      test('invokes orElse only for states without a mapper', () {
        final Iterable<String> results = states.map(
          (AsyncState<int> state) => state.maybeMap(
            dataState: (AsyncData<int> state) => 'data ${state.data}',
            orElse: () => 'else',
          ),
        );

        expect(results, ['else', 'else', 'data 42', 'else']);
      });
    });

    group('mapOrNull', () {
      test('passes the complete state to the matching mapper', () {
        final Iterable<AsyncState<int>?> results = states.map(
          (AsyncState<int> state) => state.mapOrNull<AsyncState<int>>(
            initialState: (AsyncInitial<int> state) => state,
            loadingState: (AsyncLoading<int> state) => state,
            dataState: (AsyncData<int> state) => state,
            errorState: (AsyncError<int> state) => state,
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
        expect(
          states.map((AsyncState<int> state) => state.mapOrNull<String>()),
          [null, null, null, null],
        );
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
        expect(
          [
            initial,
            loading,
            failure,
          ].map((AsyncState<int> state) => state.dataOrNull),
          [null, null, null],
        );
      });
    });

    group('data', () {
      test('returns the data of AsyncData', () {
        final AsyncState<int> state = data;

        expect(state.data, 42);
      });

      test('throws a StateError naming the current state otherwise', () {
        for (final AsyncState<int> state in [initial, loading, failure]) {
          expect(
            () => state.data,
            throwsA(
              isA<StateError>().having(
                (StateError error) => error.message,
                'message',
                contains('Current state: ${state.runtimeType}.'),
              ),
            ),
          );
        }
      });
    });

    group('mapData', () {
      String describe(int value) => 'value $value';

      tearDown(resetAsyncStateForTesting);

      test('transforms the data of AsyncData', () {
        final AsyncState<String> mapped = data.mapData(describe);

        expect(mapped, const AsyncData<String>('value 42'));
      });

      test('keeps AsyncInitial', () {
        final AsyncState<String> mapped = initial.mapData(describe);

        expect(mapped, const AsyncInitial<String>());
      });

      test('keeps the message and progress of AsyncLoading', () {
        final AsyncState<String> mapped = loading.mapData(describe);

        expect(mapped, const AsyncLoading<String>('Loading items.', 0.5));
      });

      test('keeps the error, error information and retry of AsyncError', () {
        final AsyncState<String> mapped = failure.mapData(describe);

        expect(
          mapped,
          isA<AsyncError<String>>()
              .having((AsyncError<String> e) => e.error, 'error', same(error))
              .having(
                (AsyncError<String> e) => e.stackTrace,
                'stackTrace',
                same(stackTrace),
              )
              .having(
                (AsyncError<String> e) => e.errorInfo,
                'errorInfo',
                failure.errorInfo,
              )
              .having(
                (AsyncError<String> e) => e.onRetry,
                'onRetry',
                same(retry),
              ),
        );
      });

      test('calls transform only for AsyncData', () {
        final List<int> received = <int>[];

        for (final AsyncState<int> state in states) {
          state.mapData((int value) => received.add(value));
        }

        expect(received, <int>[42]);
      });

      test('a failing transform gives an AsyncError without retry', () {
        final AsyncState<String> mapped = data.mapData(
          (int value) => throw StateError('Transform failed.'),
        );

        expect(
          mapped,
          isA<AsyncError<String>>()
              .having(
                (AsyncError<String> e) => e.error,
                'error',
                isA<StateError>(),
              )
              .having((AsyncError<String> e) => e.onRetry, 'onRetry', isNull),
        );
      });

      test('a failing transform uses the configured error mapper', () {
        configureAsyncState(
          errorInfoMapper: (Object error, StackTrace stackTrace) =>
              const ErrorInfo(message: 'Mapped.'),
        );

        final AsyncState<String> mapped = data.mapData(
          (int value) => throw StateError('Transform failed.'),
        );

        expect(
          mapped,
          isA<AsyncError<String>>().having(
            (AsyncError<String> e) => e.message,
            'message',
            'Mapped.',
          ),
        );
      });

      test('leaves the original data unchanged', () {
        const AsyncData<List<int>> numbers = AsyncData<List<int>>(<int>[
          1,
          2,
          3,
        ]);

        final AsyncState<List<int>> odd = numbers.mapData(
          (List<int> values) =>
              values.where((int value) => value.isOdd).toList(),
        );

        expect(odd.data, <int>[1, 3]);
        expect(numbers.data, <int>[1, 2, 3]);
      });

      test('mapping equal states gives equal results', () {
        for (final AsyncState<int> state in states) {
          expect(state.mapData(describe), state.mapData(describe));
        }
      });
    });
  });
}
