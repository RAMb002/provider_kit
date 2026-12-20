import 'package:async_state/async_state.dart';
import 'package:async_state/src/state/internal/combine_async_states.dart';
import 'package:test/test.dart';

import '../../support/test_error.dart';

/// Tests the combining rules shared by every `combine` and `combineInto`.
///
/// The public extensions only pass their states and data to
/// [combineAsyncStates]; they are tested in `async_state_combine_test.dart`.
void main() {
  late int combineDataCalls;

  /// Combines [states] into an [AsyncState] whose data is `'combined'`.
  AsyncState<String> combine(List<AsyncState<Object?>> states) {
    return combineAsyncStates(states, () {
      combineDataCalls++;
      return 'combined';
    });
  }

  /// Combines [states] that are expected to give an [AsyncError].
  AsyncError<String> combineError(List<AsyncState<Object?>> states) {
    return combine(states) as AsyncError<String>;
  }

  /// Combines [states] that are expected to give an [AsyncLoading].
  AsyncLoading<String> combineLoading(List<AsyncState<Object?>> states) {
    return combine(states) as AsyncLoading<String>;
  }

  /// An error state named [name], optionally retried by [onRetry].
  AsyncError<int> errorState(String name, {RetryCallback? onRetry}) {
    return AsyncError<int>(
      TestError(name),
      StackTrace.current,
      onRetry: onRetry,
    );
  }

  setUp(() => combineDataCalls = 0);

  tearDown(resetAsyncStateForTesting);

  group('combineAsyncStates', () {
    group('priority', () {
      test('is AsyncData when every state has data', () {
        expect(
          combine(<AsyncState<Object?>>[
            const AsyncData(1),
            const AsyncData('a'),
          ]),
          const AsyncData('combined'),
        );
      });

      test('is AsyncData when there are no states', () {
        expect(combine(<AsyncState<Object?>>[]), const AsyncData('combined'));
      });

      test('is AsyncLoading when a state is loading', () {
        expect(
          combine(<AsyncState<Object?>>[
            const AsyncData(1),
            const AsyncLoading<int>(),
          ]),
          const AsyncLoading<String>(),
        );
      });

      test('is AsyncInitial when a state is initial, before loading', () {
        expect(
          combine(<AsyncState<Object?>>[
            const AsyncLoading<int>(),
            const AsyncInitial<int>(),
            const AsyncData(1),
          ]),
          const AsyncInitial<String>(),
        );
      });

      test('is AsyncError when a state is an error, before all others', () {
        expect(
          combine(<AsyncState<Object?>>[
            const AsyncInitial<int>(),
            const AsyncLoading<int>(),
            const AsyncData(1),
            errorState('failed'),
          ]),
          isA<AsyncError<String>>(),
        );
      });
    });

    group('error', () {
      test('has the error, stack trace and information of the first one', () {
        final AsyncError<int> first = errorState('first');
        final AsyncError<int> second = errorState('second');

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          first,
          second,
        ]);

        expect(combined.error, first.error);
        expect(combined.stackTrace, same(first.stackTrace));
        expect(combined.errorInfo, first.errorInfo);
      });

      test('keeps the error information instead of resolving it again', () {
        final AsyncError<int> error = errorState('failed');
        configureAsyncState(
          errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped later.'),
        );

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          error,
        ]);

        expect(combined.errorInfo, error.errorInfo);
      });
    });

    group('retry', () {
      test('is null when no error can be retried', () {
        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          errorState('a'),
          errorState('b'),
        ]);

        expect(combined.onRetry, isNull);
      });

      test('is the callback itself when only one error can be retried', () {
        void retry() {}

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          errorState('a'),
          errorState('b', onRetry: retry),
        ]);

        expect(combined.onRetry, same(retry));
      });

      test('is the callback itself when every error shares it', () {
        int retries = 0;
        void retry() => retries++;

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          errorState('a', onRetry: retry),
          errorState('b', onRetry: retry),
        ]);
        combined.onRetry!();

        expect(combined.onRetry, same(retry));
        expect(retries, 1);
      });

      test('calls every distinct callback once, in order', () {
        final List<String> calls = <String>[];
        void retryA() => calls.add('a');
        void retryB() => calls.add('b');

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          errorState('a', onRetry: retryA),
          errorState('b', onRetry: retryB),
          errorState('c', onRetry: retryA),
        ]);
        combined.onRetry!();

        expect(calls, <String>['a', 'b']);
      });

      test('calls the others when one throws, then rethrows the first', () {
        final List<String> calls = <String>[];
        final StackTrace firstStackTrace = StackTrace.current;

        final AsyncError<String> combined = combineError(<AsyncState<Object?>>[
          errorState(
            'a',
            onRetry: () {
              calls.add('a');
              Error.throwWithStackTrace(const TestError('a'), firstStackTrace);
            },
          ),
          errorState('b', onRetry: () => calls.add('b')),
          errorState(
            'c',
            onRetry: () {
              calls.add('c');
              throw const TestError('c');
            },
          ),
        ]);

        Object? thrown;
        StackTrace? thrownStackTrace;
        try {
          combined.onRetry!();
        } catch (error, stackTrace) {
          thrown = error;
          thrownStackTrace = stackTrace;
        }

        expect(calls, <String>['a', 'b', 'c']);
        expect(thrown, const TestError('a'));
        expect(thrownStackTrace.toString(), firstStackTrace.toString());
      });
    });

    group('loading', () {
      test('has the message of the first loading state', () {
        final AsyncLoading<String> combined = combineLoading(
          <AsyncState<Object?>>[
            const AsyncData(1),
            const AsyncLoading<int>('first'),
            const AsyncLoading<int>('second'),
          ],
        );

        expect(combined.message, 'first');
      });

      test('keeps the first message, even when it is null', () {
        final AsyncLoading<String> combined = combineLoading(
          <AsyncState<Object?>>[
            const AsyncLoading<int>(),
            const AsyncLoading<int>('second'),
          ],
        );

        expect(combined.message, isNull);
      });

      test('averages the progress of the states that report one', () {
        final AsyncLoading<String> combined = combineLoading(
          <AsyncState<Object?>>[
            const AsyncLoading<int>(null, 0.2),
            const AsyncLoading<int>(),
            const AsyncLoading<int>(null, 0.6),
          ],
        );

        expect(combined.progress, closeTo(0.4, 1e-9));
      });

      test('has no progress when no state reports one', () {
        final AsyncLoading<String> combined = combineLoading(
          <AsyncState<Object?>>[
            const AsyncLoading<int>('a'),
            const AsyncLoading<int>('b'),
          ],
        );

        expect(combined.progress, isNull);
      });
    });

    group('data', () {
      test('is combined only when every state has data', () {
        combine(<AsyncState<Object?>>[
          const AsyncData(1),
          const AsyncInitial<int>(),
        ]);
        combine(<AsyncState<Object?>>[
          const AsyncData(1),
          const AsyncLoading<int>(),
        ]);
        combine(<AsyncState<Object?>>[
          const AsyncData(1),
          errorState('failed'),
        ]);

        expect(combineDataCalls, 0);

        combine(<AsyncState<Object?>>[const AsyncData(1), const AsyncData(2)]);

        expect(combineDataCalls, 1);
      });

      test('a failure while combining is an AsyncError without retry', () {
        final AsyncState<String> combined = combineAsyncStates<String>(
          <AsyncState<Object?>>[const AsyncData(1)],
          () => throw const TestError('combine'),
        );

        expect(
          combined,
          isA<AsyncError<String>>()
              .having(
                (AsyncError<String> error) => error.error,
                'error',
                const TestError('combine'),
              )
              .having(
                (AsyncError<String> error) => error.onRetry,
                'onRetry',
                isNull,
              ),
        );
      });

      test('a failure while combining uses the configured mapper', () {
        configureAsyncState(
          errorInfoMapper: (Object error, _) =>
              ErrorInfo(message: 'Mapped $error'),
        );

        final AsyncState<String> combined = combineAsyncStates<String>(
          <AsyncState<Object?>>[const AsyncData(1)],
          () => throw const TestError('combine'),
        );

        expect(
          combined,
          isA<AsyncError<String>>().having(
            (AsyncError<String> error) => error.errorInfo,
            'errorInfo',
            const ErrorInfo(message: 'Mapped TestError(combine)'),
          ),
        );
      });
    });

    group('equality', () {
      test('equal states combine into equal states', () {
        void retry() {}
        final AsyncError<int> error = errorState('failed', onRetry: retry);
        final List<List<AsyncState<Object?>>> inputs =
            <List<AsyncState<Object?>>>[
              <AsyncState<Object?>>[const AsyncData(1), const AsyncData('a')],
              <AsyncState<Object?>>[
                const AsyncData(1),
                const AsyncLoading<int>('loading', 0.5),
              ],
              <AsyncState<Object?>>[
                const AsyncInitial<int>(),
                const AsyncData(1),
              ],
              <AsyncState<Object?>>[error, const AsyncData(1)],
            ];

        for (final List<AsyncState<Object?>> states in inputs) {
          expect(combine(states), combine(states), reason: '$states');
        }
      });

      test('errors combined from several retries compare unequal', () {
        final List<AsyncError<int>> states = <AsyncError<int>>[
          errorState('a', onRetry: () {}),
          errorState('b', onRetry: () {}),
        ];

        expect(combine(states), isNot(combine(states)));
      });
    });
  });
}
