import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

void main() {
  group('GenerationGuard', () {
    late GenerationGuard guard;

    setUp(() => guard = GenerationGuard());

    test('starts at generation zero', () {
      expect(guard.currentGenerationToken, 0);
      expect(guard.isCurrent(0), isTrue);
    });

    group('next', () {
      test('starts and returns a new generation', () {
        final token = guard.next();

        expect(token, 1);
        expect(guard.currentGenerationToken, token);
        expect(guard.isCurrent(token), isTrue);
      });

      test('makes previous generations outdated', () {
        final first = guard.next();
        final second = guard.next();

        expect(guard.isCurrent(first), isFalse);
        expect(guard.isCurrent(second), isTrue);
      });

      test('returns strictly increasing tokens', () {
        final tokens = [for (var i = 0; i < 5; i++) guard.next()];

        expect(tokens, [1, 2, 3, 4, 5]);
      });
    });

    group('invalidate', () {
      test('makes the current generation outdated', () {
        final token = guard.next();

        guard.invalidate();

        expect(guard.isCurrent(token), isFalse);
      });

      test('advances the current token', () {
        final token = guard.next();

        guard.invalidate();

        expect(guard.currentGenerationToken, token + 1);
      });

      test('never makes an outdated generation current again', () {
        final token = guard.next();

        guard
          ..invalidate()
          ..invalidate();

        expect(guard.isCurrent(token), isFalse);
        expect(guard.next(), token + 3);
      });
    });

    group('isCurrent', () {
      test('rejects tokens that were never issued', () {
        guard.next();

        expect(guard.isCurrent(-1), isFalse);
        expect(guard.isCurrent(99), isFalse);
      });
    });
  });
}
