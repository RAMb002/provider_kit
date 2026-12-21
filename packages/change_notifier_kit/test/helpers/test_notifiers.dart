import 'package:change_notifier_kit/change_notifier_kit.dart';

/// A [StateNotifier] whose state tests can set.
class TestStateNotifier<T> extends StateNotifier<T> {
  TestStateNotifier(super.state);

  void emit(T next) => state = next;
}

/// An [AsyncStateNotifier] whose state tests can set.
class TestAsyncStateNotifier<T> extends AsyncStateNotifier<T> {
  TestAsyncStateNotifier([AsyncState<T>? state])
    : super(state ?? AsyncInitial<T>());

  void emit(AsyncState<T> next) => state = next;
}
