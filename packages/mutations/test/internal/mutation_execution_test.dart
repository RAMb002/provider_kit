import 'package:mutations/mutations.dart';
import 'package:mutations/src/internal/mutation_execution.dart';
import 'package:test/test.dart';

void main() {
  group('MutationExecution', () {
    late MutationExecution<int> execution;

    setUp(() {
      execution = MutationExecution<int>(action: () async => 1);
    });

    test('starts neither ignored, committed, nor outdated', () {
      expect(execution.ignoreReason, isNull);
      expect(execution.isCommitted, isFalse);
      expect(execution.outdated.isOutdated, isFalse);
    });

    group('ignore', () {
      test('records the reason and completes the outdated signal', () {
        execution.ignore(MutationIgnoreReason.replaced);

        expect(execution.ignoreReason, MutationIgnoreReason.replaced);
        expect(execution.outdated.isOutdated, isTrue);
      });

      test('keeps the first reason', () {
        execution.ignore(MutationIgnoreReason.replaced);
        execution.ignore(MutationIgnoreReason.reset);

        expect(execution.ignoreReason, MutationIgnoreReason.replaced);
      });

      test('has no effect once the outcome is committed', () {
        execution.commit();

        execution.ignore(MutationIgnoreReason.reset);

        expect(execution.ignoreReason, isNull);
        expect(execution.outdated.isOutdated, isFalse);
      });
    });

    group('commit', () {
      test('marks the outcome as committed', () {
        execution.commit();

        expect(execution.isCommitted, isTrue);
      });

      test('asserts when the execution is ignored', () {
        execution.ignore(MutationIgnoreReason.reset);

        expect(execution.commit, throwsA(isA<AssertionError>()));
      });
    });
  });
}
