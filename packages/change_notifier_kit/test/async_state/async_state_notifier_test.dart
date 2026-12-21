import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_notifiers.dart';

void main() {
  test('starts with the given state', () {
    final TestAsyncStateNotifier<int> notifier = TestAsyncStateNotifier<int>(
      const AsyncLoading<int>(),
    );
    addTearDown(notifier.dispose);

    expect(notifier.state, const AsyncLoading<int>());
  });

  test('notifies its listeners of each new state', () {
    final TestAsyncStateNotifier<int> notifier = TestAsyncStateNotifier<int>();
    addTearDown(notifier.dispose);
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier.subscribe(states.add);

    notifier.emit(const AsyncLoading<int>());
    notifier.emit(const AsyncData<int>(1));

    expect(states, <AsyncState<int>>[
      const AsyncLoading<int>(),
      const AsyncData<int>(1),
    ]);
  });

  test('data and dataOrNull read the data state', () {
    final TestAsyncStateNotifier<int> notifier = TestAsyncStateNotifier<int>();
    addTearDown(notifier.dispose);

    expect(() => notifier.data, throwsStateError);
    expect(notifier.dataOrNull, isNull);

    notifier.emit(const AsyncData<int>(1));

    expect(notifier.data, 1);
    expect(notifier.dataOrNull, 1);
  });
}
