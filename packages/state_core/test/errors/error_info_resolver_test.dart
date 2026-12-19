import 'dart:async';

import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

void main() {
  final error = StateError('Request failed.');
  final stackTrace = StackTrace.current;

  group('defaultErrorInfoMapper', () {
    test('uses the error string as the message', () {
      final info = defaultErrorInfoMapper(error, stackTrace);

      expect(info, ErrorInfo(message: error.toString()));
    });

    test('leaves the code empty', () {
      final info = defaultErrorInfoMapper(error, stackTrace);

      expect(info.code, isNull);
    });

    test('supports errors that are not exceptions', () {
      final info = defaultErrorInfoMapper('plain failure', stackTrace);

      expect(info, const ErrorInfo(message: 'plain failure'));
    });

    test('can be used as an ErrorInfoMapper', () {
      const ErrorInfoMapper mapper = defaultErrorInfoMapper;

      expect(mapper(error, stackTrace), ErrorInfo(message: error.toString()));
    });
  });

  group('resolveErrorInfo', () {
    group('without a mapper', () {
      test('uses the default mapper', () {
        expect(
          resolveErrorInfo(error, stackTrace),
          ErrorInfo(message: error.toString()),
        );
      });
    });

    group('with a mapper', () {
      test('returns the mapped information', () {
        final info = resolveErrorInfo(
          error,
          stackTrace,
          mapper: (_, _) => const ErrorInfo(message: 'Mapped.', code: 'mapped'),
        );

        expect(info, const ErrorInfo(message: 'Mapped.', code: 'mapped'));
      });

      test('passes the original error and stack trace to the mapper', () {
        Object? receivedError;
        StackTrace? receivedStackTrace;

        resolveErrorInfo(
          error,
          stackTrace,
          mapper: (error, stackTrace) {
            receivedError = error;
            receivedStackTrace = stackTrace;
            return const ErrorInfo(message: 'Mapped.');
          },
        );

        expect(receivedError, same(error));
        expect(receivedStackTrace, same(stackTrace));
      });

      test('calls the mapper once per resolution', () {
        var calls = 0;

        resolveErrorInfo(
          error,
          stackTrace,
          mapper: (_, _) {
            calls++;
            return const ErrorInfo(message: 'Mapped.');
          },
        );

        expect(calls, 1);
      });
    });

    group('with a failing mapper', () {
      test('falls back to the default mapper for the original error', () {
        final info = runZonedGuarded(
          () => resolveErrorInfo(
            error,
            stackTrace,
            mapper: (_, _) => throw Exception('Mapper failed.'),
          ),
          (_, _) {},
        );

        expect(info, ErrorInfo(message: error.toString()));
      });

      test('reports the mapper failure to the current zone', () {
        final reported = <(Object, StackTrace)>[];
        final mapperError = Exception('Mapper failed.');

        runZonedGuarded(
          () => resolveErrorInfo(
            error,
            stackTrace,
            mapper: (_, _) => throw mapperError,
          ),
          (error, stackTrace) => reported.add((error, stackTrace)),
        );

        expect(reported, hasLength(1));
        expect(reported.single.$1, same(mapperError));
        expect(reported.single.$2, isNot(same(stackTrace)));
      });

      test('reports thrown values that are not exceptions', () {
        final reported = <Object>[];

        runZonedGuarded(
          () => resolveErrorInfo(
            error,
            stackTrace,
            mapper: (_, _) => throw 'Mapper failed.',
          ),
          (error, _) => reported.add(error),
        );

        expect(reported, ['Mapper failed.']);
      });

      test('does not throw to the caller', () {
        runZonedGuarded(() {
          expect(
            () => resolveErrorInfo(
              error,
              stackTrace,
              mapper: (_, _) => throw Exception('Mapper failed.'),
            ),
            returnsNormally,
          );
        }, (_, _) {});
      });
    });
  });
}
