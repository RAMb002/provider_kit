import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:mutations/src/internal/source_notifier.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';

void main() {
  group('SourceNotifier', () {
    late int unsubscribeCount;
    late SourceNotifier<int> notifier;

    setUp(() {
      unsubscribeCount = 0;
      notifier = SourceNotifier<int>(
        0,
        onUnsubscribe: () => unsubscribeCount++,
      );
      addTearDown(notifier.dispose);
    });

    group('value', () {
      test('starts with the initial value', () {
        expect(notifier.value, 0);
      });

      test('delivers each new value to the subscriptions', () {
        final List<int> first = <int>[];
        final List<int> second = <int>[];
        notifier.subscribe(first.add);
        notifier.subscribe(second.add);

        notifier.value = 1;
        notifier.value = 2;

        expect(first, <int>[1, 2]);
        expect(second, <int>[1, 2]);
      });

      test('does not deliver the current value on subscribe', () {
        final List<int> values = <int>[];

        notifier.subscribe(values.add);

        expect(values, isEmpty);
      });

      test('does not notify for an equal value', () {
        final List<int> values = <int>[];
        notifier.subscribe(values.add);

        notifier.value = 0;

        expect(values, isEmpty);
      });
    });

    group('subscriptions', () {
      test('stops delivering once cancelled', () {
        final List<int> values = <int>[];
        final StateSubscription subscription = notifier.subscribe(values.add);

        notifier.value = 1;
        subscription.cancel();
        notifier.value = 2;

        expect(values, <int>[1]);
      });

      test('calls onUnsubscribe once per cancelled subscription', () {
        final StateSubscription subscription = notifier.subscribe((_) {});

        subscription.cancel();
        subscription.cancel();

        expect(unsubscribeCount, 1);
      });

      test('has subscribers until the last one is cancelled', () {
        expect(notifier.hasSubscribers, isFalse);

        final StateSubscription first = notifier.subscribe((_) {});
        final StateSubscription second = notifier.subscribe((_) {});
        expect(notifier.hasSubscribers, isTrue);

        first.cancel();
        expect(notifier.hasSubscribers, isTrue);

        second.cancel();
        expect(notifier.hasSubscribers, isFalse);
      });

      test('removes a subscription cancelled while notified once the '
          'notification ends', () {
        final List<bool> hasSubscribersWhileNotified = <bool>[];
        late final StateSubscription subscription;
        subscription = notifier.subscribe((_) {
          subscription.cancel();
          hasSubscribersWhileNotified.add(notifier.hasSubscribers);
        });

        notifier.value = 1;

        expect(hasSubscribersWhileNotified, <bool>[true]);
        expect(notifier.hasSubscribers, isFalse);
        expect(unsubscribeCount, 1);
      });

      test(
        'reports a throwing listener to the zone and notifies the others',
        () {
          final List<Object> zoneErrors = <Object>[];
          final List<int> values = <int>[];

          runZonedGuarded(() {
            notifier.subscribe(
              (_) => throw const TestError('Listener failed.'),
            );
            notifier.subscribe(values.add);

            notifier.value = 1;
          }, (Object error, StackTrace stackTrace) => zoneErrors.add(error));

          expect(zoneErrors, <Object>[const TestError('Listener failed.')]);
          expect(values, <int>[1]);
        },
      );
    });

    group('dispose', () {
      test('releases the subscriptions', () {
        notifier.subscribe((_) {});

        notifier.dispose();

        expect(notifier.isDisposed, isTrue);
        expect(notifier.hasSubscribers, isFalse);
      });

      test('ignores repeated calls', () {
        notifier.dispose();
        notifier.dispose();

        expect(notifier.isDisposed, isTrue);
      });

      test('can be called by a listener while it notifies', () {
        final List<int> skipped = <int>[];
        notifier.subscribe((_) {
          notifier.dispose();
          expect(notifier.isDisposed, isTrue);
          expect(notifier.hasSubscribers, isTrue);
        });
        notifier.subscribe(skipped.add);

        notifier.value = 1;

        expect(skipped, isEmpty);
        expect(notifier.hasSubscribers, isFalse);
      });

      test('releases the subscriptions after a nested notification ends', () {
        final List<bool> hasSubscribersAfterNested = <bool>[];
        notifier.subscribe((int value) {
          if (value == 1) {
            notifier.value = 2;
            hasSubscribersAfterNested.add(notifier.hasSubscribers);
          } else {
            notifier.dispose();
          }
        });

        notifier.value = 1;

        expect(hasSubscribersAfterNested, <bool>[true]);
        expect(notifier.hasSubscribers, isFalse);
      });
    });
  });
}
