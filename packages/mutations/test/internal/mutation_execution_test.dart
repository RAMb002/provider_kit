import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:mutations/src/internal/mutation_execution.dart';
import 'package:test/test.dart';

import '../support/mutation_fixtures.dart';

void main() {
  group('MutationExecution', () {
    late MutationExecution<int> execution;
    late bool isOutdated;

    setUp(() {
      execution = MutationExecution<int>(action: () async => 1);
      isOutdated = false;
    });

    void watchOutdated() {
      unawaited(execution.whenOutdated.then((void _) => isOutdated = true));
    }

    test('starts neither ignored nor committed', () {
      expect(execution.ignoreReason, isNull);
      expect(execution.isCommitted, isFalse);
    });

    group('ignore', () {
      test('records the reason and completes whenOutdated', () async {
        watchOutdated();

        execution.ignore(MutationIgnoreReason.replaced);
        await flushMicrotasks();

        expect(execution.ignoreReason, MutationIgnoreReason.replaced);
        expect(isOutdated, isTrue);
      });

      test('keeps the first reason', () {
        execution.ignore(MutationIgnoreReason.replaced);
        execution.ignore(MutationIgnoreReason.reset);

        expect(execution.ignoreReason, MutationIgnoreReason.replaced);
      });

      test('has no effect once the outcome is committed', () async {
        watchOutdated();
        execution.commit();

        execution.ignore(MutationIgnoreReason.reset);
        await flushMicrotasks();

        expect(execution.ignoreReason, isNull);
        expect(isOutdated, isFalse);
      });
    });

    group('whenOutdated', () {
      test(
        'completes at once when read after the execution is ignored',
        () async {
          execution.ignore(MutationIgnoreReason.disposed);

          watchOutdated();
          await flushMicrotasks();

          expect(isOutdated, isTrue);
        },
      );

      test('returns the same future on every read', () {
        expect(execution.whenOutdated, same(execution.whenOutdated));
      });

      test('does not complete while the execution is current', () async {
        watchOutdated();
        await flushMicrotasks();

        expect(isOutdated, isFalse);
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
