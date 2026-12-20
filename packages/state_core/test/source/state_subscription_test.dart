import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

void main() {
  group('StateSubscription', () {
    test('does not run onCancel before cancel', () {
      int cancels = 0;

      StateSubscription(() => cancels++);

      expect(cancels, 0);
    });

    test('runs onCancel on cancel', () {
      int cancels = 0;
      final StateSubscription subscription = StateSubscription(() => cancels++);

      subscription.cancel();

      expect(cancels, 1);
    });

    test('runs onCancel only once when cancelled repeatedly', () {
      int cancels = 0;
      final StateSubscription subscription = StateSubscription(() => cancels++);

      subscription.cancel();
      subscription.cancel();
      subscription.cancel();

      expect(cancels, 1);
    });

    test('runs onCancel only once when cancelled from onCancel', () {
      int cancels = 0;
      late final StateSubscription subscription;
      subscription = StateSubscription(() {
        cancels++;
        subscription.cancel();
      });

      subscription.cancel();

      expect(cancels, 1);
    });

    test('rethrows an onCancel error and stays cancelled', () {
      int cancels = 0;
      final StateSubscription subscription = StateSubscription(() {
        cancels++;
        throw StateError('cancel failed');
      });

      expect(subscription.cancel, throwsStateError);
      subscription.cancel();

      expect(cancels, 1);
    });

    test('keeps subscriptions independent', () {
      int firstCancels = 0;
      int secondCancels = 0;
      final StateSubscription first = StateSubscription(() => firstCancels++);
      final StateSubscription second = StateSubscription(() => secondCancels++);

      first.cancel();

      expect(firstCancels, 1);
      expect(secondCancels, 0);

      second.cancel();

      expect(secondCancels, 1);
    });
  });
}
