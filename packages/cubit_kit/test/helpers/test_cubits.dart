import 'package:cubit_kit/cubit_kit.dart';

/// Counts the active subscriptions of a source.
mixin CountsSubscribers<State> on BlocSourceMixin<State> {
  int subscriberCount = 0;

  @override
  StateSubscription subscribe(StateSourceListener<State> listener) {
    final StateSubscription subscription = super.subscribe(listener);
    subscriberCount++;

    return StateSubscription(() {
      subscriberCount--;
      subscription.cancel();
    });
  }
}

class CounterCubit extends SourceCubit<int> with CountsSubscribers<int> {
  CounterCubit([super.initialState = 0]);

  void increment() => emit(state + 1);
}

/// A [FutureCubit] whose build runs [load], recording every build and every
/// error that reaches [onError].
class TestFutureCubit<T> extends FutureCubit<T> {
  TestFutureCubit(
    this.load, {
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  });

  Future<T> Function() load;
  int builds = 0;
  final List<Object> errors = [];

  @override
  Future<T> build() {
    builds++;
    return load();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}

/// A [StreamCubit] whose build runs [open], recording every build and every
/// error that reaches [onError].
class TestStreamCubit<T> extends StreamCubit<T> {
  TestStreamCubit(
    this.open, {
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  });

  Stream<T> Function() open;
  int builds = 0;
  final List<Object> errors = [];

  @override
  Stream<T> build() {
    builds++;
    return open();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}
