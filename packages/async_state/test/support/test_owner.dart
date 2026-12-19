import 'package:async_state/async_state.dart';

/// A minimal state owner that records every published transition.
final class TestOwner<T> {
  TestOwner([this.state = const AsyncInitial()]);

  /// The authoritative state.
  AsyncState<T> state;

  /// Every state received through [setState], in order.
  final List<AsyncState<T>> published = [];

  /// Called after each publication, to simulate owner listeners.
  void Function(AsyncState<T> next)? onPublish;

  AsyncState<T> getState() => state;

  void setState(AsyncState<T> next) {
    state = next;
    published.add(next);
    onPublish?.call(next);
  }
}
