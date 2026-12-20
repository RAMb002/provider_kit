import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:async_state/src/state/async_state_configuration.dart'
    show resolveAsyncErrorInfo;
import 'package:test/test.dart';

void main() {
  final StateError error = StateError('Request failed.');
  final StackTrace stackTrace = StackTrace.current;

  tearDown(resetAsyncStateForTesting);

  group('configureAsyncState', () {
    test('uses the error string when not configured', () {
      expect(
        AsyncError<int>(error, stackTrace).errorInfo,
        ErrorInfo(message: error.toString()),
      );
    });

    test('uses the error string when configured without a mapper', () {
      configureAsyncState();

      expect(
        AsyncError<int>(error, stackTrace).errorInfo,
        ErrorInfo(message: error.toString()),
      );
    });

    test('applies the configured mapper to new error states', () {
      configureAsyncState(
        errorInfoMapper: (_, _) =>
            const ErrorInfo(message: 'Mapped.', code: 'mapped'),
      );

      expect(
        AsyncError<int>(error, stackTrace).errorInfo,
        const ErrorInfo(message: 'Mapped.', code: 'mapped'),
      );
    });

    test('passes the original error and stack trace to the mapper', () {
      Object? receivedError;
      StackTrace? receivedStackTrace;

      configureAsyncState(
        errorInfoMapper: (Object error, StackTrace stackTrace) {
          receivedError = error;
          receivedStackTrace = stackTrace;
          return const ErrorInfo(message: 'Mapped.');
        },
      );

      AsyncError<int>(error, stackTrace);

      expect(receivedError, same(error));
      expect(receivedStackTrace, same(stackTrace));
    });

    test('accepts a callable mapper class', () {
      // Mirrors a common application setup that relies on a call method.
      // ignore: implicit_call_tearoffs
      configureAsyncState(errorInfoMapper: _AppErrorInfoMapper());

      expect(
        AsyncError<int>(error, stackTrace).errorInfo,
        const ErrorInfo(message: 'Application error.', code: 'app'),
      );
    });

    test('does not call the mapper for explicit error information', () {
      int calls = 0;
      const ErrorInfo info = ErrorInfo(message: 'Explicit.');

      configureAsyncState(
        errorInfoMapper: (_, _) {
          calls++;
          return const ErrorInfo(message: 'Mapped.');
        },
      );

      final AsyncError<int> state = AsyncError<int>(
        error,
        stackTrace,
        errorInfo: info,
      );

      expect(state.errorInfo, same(info));
      expect(calls, 0);
    });

    test('does not change existing error states', () {
      final AsyncError<int> before = AsyncError<int>(error, stackTrace);

      configureAsyncState(
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
      );

      expect(before.errorInfo, ErrorInfo(message: error.toString()));
    });

    test('throws a StateError when called more than once', () {
      configureAsyncState();

      expect(
        configureAsyncState,
        throwsA(
          isA<StateError>().having(
            (StateError error) => error.message,
            'message',
            'Async state has already been configured.',
          ),
        ),
      );
    });

    test('keeps the first configuration after a rejected call', () {
      configureAsyncState(
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'First.'),
      );

      expect(
        () => configureAsyncState(
          errorInfoMapper: (_, _) => const ErrorInfo(message: 'Second.'),
        ),
        throwsStateError,
      );
      expect(AsyncError<int>(error, stackTrace).message, 'First.');
    });
  });

  group('resetAsyncStateForTesting', () {
    test('restores the default mapper', () {
      configureAsyncState(
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
      );

      resetAsyncStateForTesting();

      expect(AsyncError<int>(error, stackTrace).message, error.toString());
    });

    test('allows configuring again', () {
      configureAsyncState();

      resetAsyncStateForTesting();

      expect(configureAsyncState, returnsNormally);
    });
  });

  group('resolveAsyncErrorInfo', () {
    test('uses the configured mapper', () {
      configureAsyncState(
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
      );

      expect(
        resolveAsyncErrorInfo(error, stackTrace),
        const ErrorInfo(message: 'Mapped.'),
      );
    });

    test('falls back to the error string and reports a failing mapper', () {
      final List<Object> reported = <Object>[];
      final Exception mapperError = Exception('Mapper failed.');

      configureAsyncState(errorInfoMapper: (_, _) => throw mapperError);

      final ErrorInfo? info = runZonedGuarded(
        () => resolveAsyncErrorInfo(error, stackTrace),
        (Object error, _) => reported.add(error),
      );

      expect(info, ErrorInfo(message: error.toString()));
      expect(reported, [same(mapperError)]);
    });

    test('a failing mapper still produces an error state', () {
      final List<Object> reported = <Object>[];

      configureAsyncState(
        errorInfoMapper: (_, _) => throw Exception('Mapper failed.'),
      );

      final AsyncError<int>? state = runZonedGuarded(
        () => AsyncError<int>(error, stackTrace),
        (Object error, _) => reported.add(error),
      );

      expect(state?.errorInfo, ErrorInfo(message: error.toString()));
      expect(reported, hasLength(1));
    });
  });
}

final class _AppErrorInfoMapper {
  ErrorInfo call(Object error, StackTrace stackTrace) {
    return const ErrorInfo(message: 'Application error.', code: 'app');
  }
}
