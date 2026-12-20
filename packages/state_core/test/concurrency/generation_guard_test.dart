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
        final int token = guard.next();

        expect(token, 1);
        expect(guard.currentGenerationToken, token);
        expect(guard.isCurrent(token), isTrue);
      });

      test('makes previous generations outdated', () {
        final int first = guard.next();
        final int second = guard.next();

        expect(guard.isCurrent(first), isFalse);
        expect(guard.isCurrent(second), isTrue);
      });

      test('returns strictly increasing tokens', () {
        final List<int> tokens = <int>[
          for (int i = 0; i < 5; i++) guard.next(),
        ];

        expect(tokens, [1, 2, 3, 4, 5]);
      });
    });

    group('invalidate', () {
      test('makes the current generation outdated', () {
        final int token = guard.next();

        guard.invalidate();

        expect(guard.isCurrent(token), isFalse);
      });

      test('advances the current token', () {
        final int token = guard.next();

        guard.invalidate();

        expect(guard.currentGenerationToken, token + 1);
      });

      test('never makes an outdated generation current again', () {
        final int token = guard.next();

        guard
          ..invalidate()
          ..invalidate();

        expect(guard.isCurrent(token), isFalse);
        expect(guard.next(), token + 3);
      });
    });

    group('whenOutdated', () {
      /// Whether [signal] has completed, after pending microtasks have run.
      Future<bool> hasCompleted(Future<void> signal) async {
        bool completed = false;
        signal.then((void _) => completed = true);
        await pumpEventQueue();
        return completed;
      }

      test('stays pending while the generation is current', () async {
        final int token = guard.next();

        expect(await hasCompleted(guard.whenOutdated(token)), isFalse);
      });

      test('completes when a new generation starts', () async {
        final int token = guard.next();
        final Future<void> signal = guard.whenOutdated(token);

        guard.next();

        expect(await hasCompleted(signal), isTrue);
      });

      test('completes when the generation is invalidated', () async {
        final int token = guard.next();
        final Future<void> signal = guard.whenOutdated(token);

        guard.invalidate();

        expect(await hasCompleted(signal), isTrue);
      });

      test('completes right away for an outdated generation', () async {
        final int token = guard.next();
        guard.next();

        expect(await hasCompleted(guard.whenOutdated(token)), isTrue);
      });

      test('notifies every caller of the same generation', () async {
        final int token = guard.next();
        final Future<void> first = guard.whenOutdated(token);
        final Future<void> second = guard.whenOutdated(token);

        guard.invalidate();

        expect(await hasCompleted(first), isTrue);
        expect(await hasCompleted(second), isTrue);
      });

      test('gives the new generation its own pending signal', () async {
        final int token = guard.next();
        guard.whenOutdated(token).ignore();

        final int nextToken = guard.next();

        expect(await hasCompleted(guard.whenOutdated(nextToken)), isFalse);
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
