import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

void main() {
  group('ErrorInfo', () {
    group('construction', () {
      test('stores message and code', () {
        const info = ErrorInfo(
          message: 'Something went wrong.',
          code: 'unknown_error',
        );

        expect(info.message, 'Something went wrong.');
        expect(info.code, 'unknown_error');
      });

      test('code defaults to null', () {
        const info = ErrorInfo(message: 'Something went wrong.');

        expect(info.code, isNull);
      });

      test('stores an empty message as provided', () {
        const info = ErrorInfo(message: '');

        expect(info.message, isEmpty);
      });
    });

    group('equality', () {
      test('instances with equal values are equal', () {
        const first = ErrorInfo(message: 'Failed.', code: 'failed');
        const second = ErrorInfo(message: 'Failed.', code: 'failed');

        expect(first, equals(second));
        expect(first.hashCode, second.hashCode);
      });

      test('instances without codes and equal messages are equal', () {
        const first = ErrorInfo(message: 'Failed.');
        const second = ErrorInfo(message: 'Failed.');

        expect(first, equals(second));
        expect(first.hashCode, second.hashCode);
      });

      test('instances with different messages are not equal', () {
        const first = ErrorInfo(message: 'Failed.', code: 'failed');
        const second = ErrorInfo(message: 'Denied.', code: 'failed');

        expect(first, isNot(equals(second)));
      });

      test('instances with different codes are not equal', () {
        const first = ErrorInfo(message: 'Failed.', code: 'failed');
        const second = ErrorInfo(message: 'Failed.', code: 'denied');

        expect(first, isNot(equals(second)));
      });

      test('a missing code differs from a present code', () {
        const first = ErrorInfo(message: 'Failed.');
        const second = ErrorInfo(message: 'Failed.', code: 'failed');

        expect(first, isNot(equals(second)));
        expect(second, isNot(equals(first)));
      });

      test('is not equal to other types', () {
        const info = ErrorInfo(message: 'Failed.');

        expect(info, isNot(equals('Failed.')));
      });
    });

    group('toString', () {
      test('includes message and code', () {
        const info = ErrorInfo(
          message: 'Something went wrong.',
          code: 'unknown_error',
        );

        expect(
          info.toString(),
          'ErrorInfo(message: Something went wrong., code: unknown_error)',
        );
      });

      test('shows a missing code as null', () {
        const info = ErrorInfo(message: 'Something went wrong.');

        expect(
          info.toString(),
          'ErrorInfo(message: Something went wrong., code: null)',
        );
      });
    });
  });
}
