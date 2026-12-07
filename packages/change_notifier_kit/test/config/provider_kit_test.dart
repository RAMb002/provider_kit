import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

final class _TestObserver extends NotifierObserver {
  const _TestObserver();
}

void main() {
  setUp(() {
    ChangeNotifierKit.resetForTesting();
  });

  group('ChangeNotifierKit', () {
    group('default error mapper', () {
      test('uses error.toString() when no mapper is configured', () {
        final error = Exception('Something went wrong.');
        final stackTrace = StackTrace.current;

        final info = ChangeNotifierKit.resolveErrorInfo(error, stackTrace);

        expect(info.message, error.toString());
        expect(info.code, isNull);
      });

      test('uses the default mapper when configured without a mapper', () {
        ChangeNotifierKit.configure();

        final error = Exception('Something went wrong.');
        final stackTrace = StackTrace.current;

        final info = ChangeNotifierKit.resolveErrorInfo(error, stackTrace);

        expect(info.message, error.toString());
        expect(info.code, isNull);
      });
    });

    group('custom error mapper', () {
      test('uses the configured mapper', () {
        ChangeNotifierKit.configure(
          errorInfoMapper: (error, stackTrace) {
            return const ErrorInfo(
              message: 'Unable to sign in.',
              code: 'invalid_credentials',
            );
          },
        );

        final info = ChangeNotifierKit.resolveErrorInfo(
          Exception('original error'),
          StackTrace.current,
        );

        expect(info.message, 'Unable to sign in.');
        expect(info.code, 'invalid_credentials');
      });

      test('passes the original error and stack trace to the mapper', () {
        final originalError = Exception('Original error');
        final originalStackTrace = StackTrace.current;

        Object? receivedError;
        StackTrace? receivedStackTrace;

        ChangeNotifierKit.configure(
          errorInfoMapper: (error, stackTrace) {
            receivedError = error;
            receivedStackTrace = stackTrace;

            return const ErrorInfo(message: 'Mapped error.');
          },
        );

        final info = ChangeNotifierKit.resolveErrorInfo(
          originalError,
          originalStackTrace,
        );

        expect(receivedError, same(originalError));
        expect(receivedStackTrace, same(originalStackTrace));
        expect(info.message, 'Mapped error.');
      });

      test(
        'reports mapper errors to Flutter and falls back to the default mapper',
        () {
          final mapperError = StateError('mapper failed');
          final originalError = Exception('Original operation error');
          final originalStackTrace = StackTrace.current;

          final reportedErrors = <FlutterErrorDetails>[];
          final previousHandler = FlutterError.onError;

          FlutterError.onError = reportedErrors.add;
          addTearDown(() => FlutterError.onError = previousHandler);

          ChangeNotifierKit.configure(
            errorInfoMapper: (error, stackTrace) {
              throw mapperError;
            },
          );

          final info = ChangeNotifierKit.resolveErrorInfo(
            originalError,
            originalStackTrace,
          );

          // Falls back to the default mapper using the original error.
          expect(info.message, originalError.toString());
          expect(info.code, isNull);

          // Reports the mapper's exception to Flutter.
          expect(reportedErrors, hasLength(1));
          expect(reportedErrors.single.exception, same(mapperError));
        },
      );
    });

    group('default mutation concurrency', () {
      test('defaults to parallel when not configured', () {
        expect(
          ChangeNotifierKit.defaultMutationConcurrency,
          MutationConcurrency.parallel,
        );
      });

      test('defaults to parallel when configured without an override', () {
        ChangeNotifierKit.configure();

        expect(
          ChangeNotifierKit.defaultMutationConcurrency,
          MutationConcurrency.parallel,
        );
      });

      test('uses the configured mutation concurrency', () {
        ChangeNotifierKit.configure(
          mutationConcurrency: MutationConcurrency.ignoreIfBusy,
        );

        expect(
          ChangeNotifierKit.defaultMutationConcurrency,
          MutationConcurrency.ignoreIfBusy,
        );
      });
    });

    group('observer configuration', () {
      test('accepts a custom observer', () {
        const observer = _TestObserver();

        expect(
          () => ChangeNotifierKit.configure(observer: observer),
          returnsNormally,
        );
      });

      test('accepts mapper and observer together', () {
        const observer = _TestObserver();

        expect(
          () => ChangeNotifierKit.configure(
            errorInfoMapper: (error, stackTrace) {
              return const ErrorInfo(
                message: 'Mapped error.',
                code: 'mapped_error',
              );
            },
            observer: observer,
          ),
          returnsNormally,
        );

        final info = ChangeNotifierKit.resolveErrorInfo(
          Exception('original error'),
          StackTrace.current,
        );

        expect(info.message, 'Mapped error.');
        expect(info.code, 'mapped_error');
      });
    });

    group('configuration', () {
      test('can be configured once', () {
        expect(() => ChangeNotifierKit.configure(), returnsNormally);
      });

      test('throws StateError when configured more than once', () {
        ChangeNotifierKit.configure();

        expect(
          () => ChangeNotifierKit.configure(),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'ChangeNotifierKit has already been configured.',
            ),
          ),
        );
      });
    });

    group('resetForTesting', () {
      test('resets configuration state', () {
        ChangeNotifierKit.configure();

        ChangeNotifierKit.resetForTesting();

        expect(() => ChangeNotifierKit.configure(), returnsNormally);
      });

      test('restores the default error mapper', () {
        ChangeNotifierKit.configure(
          errorInfoMapper: (error, stackTrace) {
            return const ErrorInfo(
              message: 'Custom error.',
              code: 'custom_error',
            );
          },
        );

        ChangeNotifierKit.resetForTesting();

        final error = Exception('Original error');

        final info = ChangeNotifierKit.resolveErrorInfo(
          error,
          StackTrace.current,
        );

        expect(info.message, error.toString());
        expect(info.code, isNull);
      });

      test('restores the default mutation concurrency', () {
        ChangeNotifierKit.configure(
          mutationConcurrency: MutationConcurrency.queue,
        );

        ChangeNotifierKit.resetForTesting();

        expect(
          ChangeNotifierKit.defaultMutationConcurrency,
          MutationConcurrency.parallel,
        );
      });
    });
  });
}
