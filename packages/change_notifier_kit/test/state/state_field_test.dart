import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts with the given state', () {
    final StateField<String> field = StateField<String>('a');
    addTearDown(field.dispose);

    expect(field.state, 'a');
  });

  test('notifies its listeners of each new state', () {
    final StateField<int> field = StateField<int>(0);
    addTearDown(field.dispose);
    int notifications = 0;
    field.addListener(() => notifications++);

    field.state = 1;
    field.state = 1;
    field.state = 2;

    expect(field.state, 2);
    expect(notifications, 2);
  });

  test('subscribe calls the listener with each new state until cancelled', () {
    final StateField<int> field = StateField<int>(0);
    addTearDown(field.dispose);
    final List<int> states = <int>[];

    final StateSubscription subscription = field.subscribe(states.add);
    field.state = 1;
    subscription.cancel();
    field.state = 2;

    expect(states, <int>[1]);
  });

  test('is mounted until disposed, and dispose is idempotent', () {
    final StateField<int> field = StateField<int>(0);
    expect(field.mounted, isTrue);

    field.dispose();
    field.dispose();

    expect(field.mounted, isFalse);
  });

  test('throws when the state is set after disposal', () {
    final StateField<int> field = StateField<int>(0)..dispose();

    expect(() => field.state = 1, throwsA(isA<AssertionError>()));
    expect(field.state, 0);
  });
}
