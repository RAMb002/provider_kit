import 'dart:async';

import 'package:mutations/src/internal/outdated_signal.dart';
import 'package:test/test.dart';

import '../support/mutation_fixtures.dart';

void main() {
  group('OutdatedSignal', () {
    late OutdatedSignal signal;
    late bool isCompleted;

    setUp(() {
      signal = OutdatedSignal();
      isCompleted = false;
    });

    void watch() {
      unawaited(signal.future.then((void _) => isCompleted = true));
    }

    test('starts current', () async {
      watch();
      await flushMicrotasks();

      expect(signal.isOutdated, isFalse);
      expect(isCompleted, isFalse);
    });

    test('completes its future when completed', () async {
      watch();

      signal.complete();
      await flushMicrotasks();

      expect(signal.isOutdated, isTrue);
      expect(isCompleted, isTrue);
    });

    test('completes a future read after it was completed', () async {
      signal.complete();

      watch();
      await flushMicrotasks();

      expect(isCompleted, isTrue);
    });

    test('returns the same future on every read', () {
      expect(signal.future, same(signal.future));
    });

    group('release', () {
      test('drops a future that has not completed', () async {
        watch();

        signal.release();
        signal.complete();
        await flushMicrotasks();

        expect(signal.isOutdated, isFalse);
        expect(isCompleted, isFalse);
      });

      test('returns a new future that never completes afterwards', () async {
        final Future<void> beforeRelease = signal.future;

        signal.release();
        watch();
        signal.complete();
        await flushMicrotasks();

        expect(signal.future, isNot(same(beforeRelease)));
        expect(signal.future, isNot(same(signal.future)));
        expect(isCompleted, isFalse);
      });

      test('keeps an outdated signal outdated', () async {
        signal.complete();

        signal.release();
        watch();
        await flushMicrotasks();

        expect(signal.isOutdated, isTrue);
        expect(isCompleted, isTrue);
      });

      test('keeps a completed future completed', () async {
        final Future<void> beforeRelease = signal.future;
        signal.complete();

        signal.release();

        await expectLater(beforeRelease, completes);
      });
    });

    test('can be completed more than once', () async {
      watch();

      signal.complete();
      signal.complete();
      await flushMicrotasks();

      expect(signal.isOutdated, isTrue);
      expect(isCompleted, isTrue);
    });
  });
}
